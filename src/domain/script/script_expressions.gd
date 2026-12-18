class_name ScriptExpressions
extends RefCounted
## The expression half of [ScriptCompiler]: emits instructions for expressions, resolves names
## (local slot, global, host value) and checks calls.

## Binary operators by code (the [code]a[/code] of a BINARY instruction).
const BINARY_OPS: Array[String] = [
	"+", "-", "*", "/", "%", "**", "==", "!=", "===", "!==", "<", ">", "<=", ">=", "in"
]
const UNARY_OPS: Array[String] = ["-", "!", "+"]

var code := ScriptCode.new()
var host: ScriptHost

# Scopes of the function being compiled, innermost last: name -> slot.
var _scopes: Array[Dictionary] = []
var _consts: Dictionary[String, bool] = {}
var _function: ScriptFunction
var _line := 0

#region Emitting


func _emit(op: ScriptCode.Op, a := 0, b := 0) -> int:
	code.ops.append_array([op, a, b])
	code.lines.append(_line)
	return code.lines.size() - 1


## The index the next instruction gets.
func _here() -> int:
	return code.lines.size()


# Point the jump at [param at] to [param to] (default: here).
func _patch(at: int, to := -1) -> void:
	code.ops[at * 3 + 1] = _here() if to < 0 else to


func _const(v: Variant) -> void:
	_emit(ScriptCode.Op.CONST, code.constant(v))


func _problem(node: ScriptNode, message: String) -> void:
	var line := node.line if node else _line
	var col := node.col if node else 0
	code.problems.append("line %d: %s" % [line, message])
	code.problem_places.append([line, col, message])


#endregion
#region Names


func _declare(node: ScriptNode, name: String, is_const := false) -> int:
	if _scopes[-1].has(name):
		_problem(node, "'%s' is already declared here" % name)
	var slot := _function.locals
	_function.locals += 1
	_scopes[-1][name] = slot
	_consts[_key(slot)] = is_const
	return slot


func _key(slot: int) -> String:
	return "%s:%d" % [_function.name, slot]


func _local(name: String) -> int:
	for i in range(_scopes.size() - 1, -1, -1):
		if _scopes[i].has(name):
			return _scopes[i][name]
	return -1


func _is_global(name: String) -> bool:
	return name in code.globals or (code.library != null and name in code.library.globals)


func _load_name(node: ScriptNode) -> void:
	var slot := _local(node.name)
	if slot >= 0:
		_emit(ScriptCode.Op.LOAD_LOCAL, slot)
	elif _is_global(node.name):
		_emit(ScriptCode.Op.LOAD_GLOBAL, code.constant(node.name))
	elif host.has_value(node.name):
		_emit(ScriptCode.Op.LOAD_HOST, code.constant(node.name))
	else:
		if code.find_function(node.name) or host.has_function(node.name):
			_problem(node, "%s is a function: call it with %s(...)" % [node.name, node.name])
		else:
			_problem(node, "unknown name '%s'" % node.name)
		_const(null)


func _store_name(node: ScriptNode) -> void:
	var slot := _local(node.name)
	if slot >= 0:
		if _consts.get(_key(slot), false):
			_problem(node, "'%s' is a const and cannot change" % node.name)
		_emit(ScriptCode.Op.STORE_LOCAL, slot)
	elif _is_global(node.name):
		var lib := code.library
		if node.name in code.global_consts or (lib != null and node.name in lib.global_consts):
			_problem(node, "'%s' is a const and cannot change" % node.name)
		_emit(ScriptCode.Op.STORE_GLOBAL, code.constant(node.name))
	else:
		var hint := " (declare it first: let %s = ...)" % node.name
		_problem(node, "unknown name '%s'%s" % [node.name, hint])


#endregion
#region Expressions


func _expr(e: ScriptNode) -> void:
	_line = e.line
	match e.kind:
		ScriptNode.Kind.LITERAL:
			_const(e.value)
		ScriptNode.Kind.NAME:
			_load_name(e)
		ScriptNode.Kind.ARRAY:
			for item in e.list:
				_expr(item)
			_emit(ScriptCode.Op.MAKE_ARRAY, e.list.size())
		ScriptNode.Kind.OBJECT:
			for item in e.list:
				_expr(item)
			_emit(ScriptCode.Op.MAKE_OBJECT, code.constant(e.names), e.list.size())
		ScriptNode.Kind.MEMBER:
			_expr(e.a)
			_emit(ScriptCode.Op.GET_MEMBER, code.constant(e.name))
		ScriptNode.Kind.INDEX:
			_expr(e.a)
			_expr(e.b)
			_emit(ScriptCode.Op.GET_INDEX)
		ScriptNode.Kind.CALL:
			_call(e)
		ScriptNode.Kind.BINARY:
			_expr(e.a)
			_expr(e.b)
			_emit(ScriptCode.Op.BINARY, BINARY_OPS.find(e.op))
		ScriptNode.Kind.UNARY:
			_expr(e.a)
			_emit(ScriptCode.Op.UNARY, UNARY_OPS.find(e.op))
		ScriptNode.Kind.LOGICAL:
			_expr(e.a)
			_emit(ScriptCode.Op.DUP)
			var jump := _emit(ScriptCode.Op.JUMP_FALSE if e.op == "&&" else ScriptCode.Op.JUMP_TRUE)
			_emit(ScriptCode.Op.POP)
			_expr(e.b)
			_patch(jump)
		ScriptNode.Kind.TERNARY:
			_expr(e.a)
			var to_else := _emit(ScriptCode.Op.JUMP_FALSE)
			_expr(e.b)
			var to_end := _emit(ScriptCode.Op.JUMP)
			_patch(to_else)
			_expr(e.c)
			_patch(to_end)
		ScriptNode.Kind.ASSIGN:
			_assign(e)
		ScriptNode.Kind.UPDATE:
			_update(e)


func _call(e: ScriptNode) -> void:
	if e.a.kind == ScriptNode.Kind.MEMBER:
		_expr(e.a.a)
		for arg in e.list:
			_expr(arg)
		_line = e.line
		_emit(ScriptCode.Op.CALL_METHOD, code.constant(e.a.name), e.list.size())
		return
	if e.a.kind != ScriptNode.Kind.NAME:
		_problem(e, "only named functions can be called")
		_const(null)
		return
	var name := e.a.name
	var fn := code.find_function(name)
	var low := fn.params.size() - fn.optional if fn else 0
	var high := fn.params.size() if fn else 0
	if fn == null and host.has_function(name):
		low = host.docs[name].min_args()
		high = host.docs[name].max_args()
	elif fn == null:
		_problem(e, "unknown function '%s'" % name)
	var n := e.list.size()
	if (fn or host.has_function(name)) and (n < low or (high >= 0 and n > high)):
		var want := (
			str(low) if low == high else "%d to %s" % [low, "any" if high < 0 else str(high)]
		)
		_problem(e, "%s takes %s argument(s), not %d" % [name, want, n])
	for i in n:
		var arg := e.list[i]
		if arg.kind == ScriptNode.Kind.LITERAL and fn == null:
			var issue := host.check_literal(name, i, arg.value)
			if issue != "":
				_problem(arg, issue)
		_expr(arg)
	_line = e.line
	_emit(ScriptCode.Op.CALL, code.constant(name), n)


# [param target] = value on the stack top, leaving the value.
func _store(target: ScriptNode) -> void:
	_line = target.line
	match target.kind:
		ScriptNode.Kind.NAME:
			_store_name(target)
		ScriptNode.Kind.MEMBER:
			_emit(ScriptCode.Op.SET_MEMBER, code.constant(target.name))
		ScriptNode.Kind.INDEX:
			_emit(ScriptCode.Op.SET_INDEX)


# Put what the target needs (object, index) on the stack; with [param read], also its value.
func _target_parts(target: ScriptNode, read: bool) -> void:
	match target.kind:
		ScriptNode.Kind.MEMBER:
			_expr(target.a)
			if read:
				_emit(ScriptCode.Op.DUP)
				_emit(ScriptCode.Op.GET_MEMBER, code.constant(target.name))
		ScriptNode.Kind.INDEX:
			_expr(target.a)
			_expr(target.b)
			if read:
				_emit(ScriptCode.Op.DUP2)
				_emit(ScriptCode.Op.GET_INDEX)
		ScriptNode.Kind.NAME:
			if read:
				_load_name(target)


func _assign(e: ScriptNode) -> void:
	var compound := e.op != "="
	_target_parts(e.a, compound)
	_expr(e.b)
	if compound:
		_emit(ScriptCode.Op.BINARY, BINARY_OPS.find(e.op.left(1)))
	_store(e.a)


func _update(e: ScriptNode) -> void:
	# Both forms give the new value; x++ as a statement is what scripts use.
	_target_parts(e.a, true)
	_const(1)
	_emit(ScriptCode.Op.BINARY, BINARY_OPS.find(e.op.left(1)))
	_store(e.a)
	if not e.flag:  # x++ gives the old value
		_const(1)
		_emit(ScriptCode.Op.BINARY, BINARY_OPS.find("-" if e.op == "++" else "+"))

#endregion

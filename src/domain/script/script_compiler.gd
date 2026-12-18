class_name ScriptCompiler
extends ScriptExpressions
## Compiles script source into a [ScriptCode]: statements here, expressions in
## [ScriptExpressions]. Everything wrong (syntax, unknown names and functions, wrong argument
## counts, break outside a loop, ...) lands in the code's problems with its line.
##
## Functions are declared at the top level and may be used before they are written. In the
## mission script ([param is_library]) top-level let / const are globals every trigger sees;
## its functions named after events ([member ScriptHost.events]) are event handlers.

# Open loops, innermost last: {"breaks": [jump indices], "continue_to": index or -1,
# "continues": [jump indices], "pops": values to drop when leaving}.
var _loops: Array[Dictionary] = []


## Compile [param source] against [param p_host]; [param library] is the mission script's
## code (null for the mission script itself).
static func compile(
	source: String, p_host: ScriptHost, library: ScriptCode = null, is_library := false
) -> ScriptCode:
	var c := ScriptCompiler.new()
	c.host = p_host
	c.code.library = library
	var parser := ScriptParser.new(source)
	if parser.error != "":
		c.code.problems.append("line %d: %s" % [parser.error_line, parser.error])
		c.code.problem_places.append([parser.error_line, parser.error_col, parser.error])
		return c.code
	c._compile(parser.program, is_library)
	return c.code


func _compile(program: ScriptNode, is_library: bool) -> void:
	var bodies: Array[ScriptNode] = []
	for s in program.list:
		if s.kind == ScriptNode.Kind.FUNCTION:
			_declare_function(s, is_library)
			bodies.append(s)
		elif is_library and s.kind == ScriptNode.Kind.LET:
			if s.name in code.globals:
				_problem(s, "'%s' is already declared" % s.name)
			code.globals.append(s.name)
			if s.flag:
				code.global_consts.append(s.name)
	_function = code.main
	_function.name = ""
	_function.code = code
	_function.entry = _here()
	_scopes = [{}]
	for s in program.list:
		if s.kind != ScriptNode.Kind.FUNCTION:
			code.top_statements += 1
			if is_library and s.kind == ScriptNode.Kind.LET:
				_line = s.line
				_value_or_null(s.a)
				_emit(ScriptCode.Op.STORE_GLOBAL, code.constant(s.name))
				_emit(ScriptCode.Op.POP)
			else:
				_statement(s)
	_const(null)
	_emit(ScriptCode.Op.RETURN)
	for s in bodies:
		_function_body(s)


func _declare_function(s: ScriptNode, is_library: bool) -> void:
	if code.functions.has(s.name) or host.has_function(s.name):
		_problem(s, "a function '%s' already exists" % s.name)
		return
	var fn := ScriptFunction.new()
	fn.name = s.name
	fn.code = code
	fn.params = s.names
	fn.line = s.line
	for i in s.list.size():
		if s.list[i] != null:
			fn.optional = s.list.size() - i
			break
	code.functions[s.name] = fn
	var event: ScriptDoc = host.events.get(s.name)
	var looks_like_event := (
		s.name.length() > 2 and s.name.begins_with("on") and s.name[2] == s.name[2].to_upper()
	)
	if is_library and looks_like_event and event == null:
		_problem(s, "there is no event '%s' (see the event list in the help)" % s.name)
	elif event and s.names.size() > event.max_args():
		_problem(s, "%s gets %d value(s): %s" % [s.name, event.max_args(), event.params])


func _function_body(s: ScriptNode) -> void:
	var fn: ScriptFunction = code.functions.get(s.name)
	if fn == null or fn.code != code:
		return
	_function = fn
	_scopes = [{}]
	_line = s.line
	for p in s.names:
		_declare(s, p)
	fn.entry = _here()
	for i in s.list.size():  # defaults for parameters left out
		var default := s.list[i]
		if default == null:
			continue
		var given := _emit(ScriptCode.Op.ARG_GIVEN, i)
		var skip := _emit(ScriptCode.Op.JUMP_TRUE)
		_expr(default)
		_emit(ScriptCode.Op.STORE_LOCAL, i)
		_emit(ScriptCode.Op.POP)
		_patch(skip)
		code.lines[given] = s.line
	_block(s.a, false)
	_const(null)
	_emit(ScriptCode.Op.RETURN)


#region Statements


func _statement(s: ScriptNode) -> void:
	_line = s.line
	match s.kind:
		ScriptNode.Kind.EXPR:
			_expr(s.a)
			_emit(ScriptCode.Op.POP)
		ScriptNode.Kind.LET:
			_value_or_null(s.a)
			_emit(ScriptCode.Op.STORE_LOCAL, _declare(s, s.name, s.flag))
			_emit(ScriptCode.Op.POP)
		ScriptNode.Kind.BLOCK:
			_block(s, true)
		ScriptNode.Kind.IF:
			_if(s)
		ScriptNode.Kind.WHILE:
			_while(s)
		ScriptNode.Kind.FOR:
			_for(s)
		ScriptNode.Kind.FOR_OF, ScriptNode.Kind.FOR_IN:
			_for_of(s)
		ScriptNode.Kind.BREAK, ScriptNode.Kind.CONTINUE:
			_leave(s)
		ScriptNode.Kind.RETURN:
			_value_or_null(s.a)
			_emit(ScriptCode.Op.RETURN)
		ScriptNode.Kind.FUNCTION:
			_problem(s, "functions go at the top level, not inside other code")


func _block(b: ScriptNode, scoped: bool) -> void:
	if scoped:
		_scopes.append({})
	for s in b.list:
		_statement(s)
	if scoped:
		_scopes.pop_back()


func _value_or_null(e: ScriptNode) -> void:
	if e:
		_expr(e)
	else:
		_const(null)


func _if(s: ScriptNode) -> void:
	_expr(s.a)
	var to_else := _emit(ScriptCode.Op.JUMP_FALSE)
	_block(s.b, true)
	if s.c == null:
		_patch(to_else)
		return
	var to_end := _emit(ScriptCode.Op.JUMP)
	_patch(to_else)
	if s.c.kind == ScriptNode.Kind.IF:
		_if(s.c)
	else:
		_block(s.c, true)
	_patch(to_end)


func _while(s: ScriptNode) -> void:
	var top := _here()
	_expr(s.a)
	var out := _emit(ScriptCode.Op.JUMP_FALSE)
	_loops.append({"breaks": [], "continues": [], "pops": 0})
	_block(s.b, true)
	_emit(ScriptCode.Op.JUMP, top)
	_close_loop(top)
	_patch(out)


func _for(s: ScriptNode) -> void:
	_scopes.append({})
	if s.a:
		_statement(s.a)
	var top := _here()
	var out := -1
	if s.b:
		_expr(s.b)
		out = _emit(ScriptCode.Op.JUMP_FALSE)
	_loops.append({"breaks": [], "continues": [], "pops": 0})
	_block(s.d, true)
	var next := _here()
	if s.c:
		_statement(s.c)
	_emit(ScriptCode.Op.JUMP, top)
	_close_loop(next)
	if out >= 0:
		_patch(out)
	_scopes.pop_back()


func _for_of(s: ScriptNode) -> void:
	_expr(s.a)
	_emit(ScriptCode.Op.ITER_START, 1 if s.kind == ScriptNode.Kind.FOR_IN else 0)
	_scopes.append({})
	var slot := _declare(s, s.name)
	var top := _emit(ScriptCode.Op.ITER_NEXT, 0, slot)
	_loops.append({"breaks": [], "continues": [], "pops": 1})
	_block(s.b, true)
	_emit(ScriptCode.Op.JUMP, top)
	_close_loop(top)
	_patch(top)  # ITER_NEXT jumps here when done, having dropped the iterator
	_scopes.pop_back()


func _leave(s: ScriptNode) -> void:
	if _loops.is_empty():
		_problem(
			s, "%s outside a loop" % ("break" if s.kind == ScriptNode.Kind.BREAK else "continue")
		)
		return
	var loop := _loops[-1]
	if s.kind == ScriptNode.Kind.BREAK:
		for i: int in loop["pops"]:
			_emit(ScriptCode.Op.POP)
		(loop["breaks"] as Array).append(_emit(ScriptCode.Op.JUMP))
	else:
		(loop["continues"] as Array).append(_emit(ScriptCode.Op.JUMP))


# Point the open loop's continues at [param continue_to] and its breaks here.
func _close_loop(continue_to: int) -> void:
	var loop: Dictionary = _loops.pop_back()
	for at: int in loop["continues"]:
		_patch(at, continue_to)
	for at: int in loop["breaks"]:
		_patch(at)

#endregion

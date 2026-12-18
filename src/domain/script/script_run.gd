class_name ScriptRun
extends RefCounted
## One run of compiled script code: its stack, call frames and where it is. A run stops at a
## wait (sleep, a blocking dialog) and goes on from there when [method resume] is called
## again, inside loops and functions too. A mistake while running ([member error]) ends it.

## What a stopped run waits for.
enum Wait { NONE, MISSION_TIME, REAL_TIME, DIALOG }

## Instructions a run may take without waiting before it is stopped as an endless loop.
const STEP_LIMIT := 200000
## Calls inside calls a run may make.
const DEPTH_LIMIT := 200

## Who owns the run, for messages, e.g. "trigger bridge (on activate)".
var label: String
var wait: Wait = Wait.NONE
## The time a timed wait ends on its clock.
var wait_until_s: float = 0.0
## The dialog a DIALOG wait is for.
var wait_dialog: RefCounted = null
## Values the host gives this run by name (e.g. "trigger").
var context: Dictionary = {}
## Shared by every run of a mission: the mission script's globals.
var globals: Dictionary = {}
## What went wrong, "line N: ..."; "" if nothing.
var error := ""
## The value the top level returned (a condition's answer).
var result: Variant = null
## Forbid waits (conditions must answer at once).
var no_waits := false

var _host: ScriptHost
var _stack: Array = []
# Frames, innermost last: [code, function, next instruction, locals, args given, stack base].
var _frames: Array[Array] = []


## A run of [param fn] (the top level when null) of [param code] with [param args].
func _init(
	code: ScriptCode,
	host: ScriptHost,
	p_label: String,
	p_globals: Dictionary,
	fn: ScriptFunction = null,
	args: Array = []
) -> void:
	_host = host
	label = p_label
	globals = p_globals
	if not code.problems.is_empty():
		error = "the script has problems: " + code.problems[0]
		return
	_enter(fn if fn else code.main, args)


## True once the run ended (or failed).
func is_done() -> bool:
	return _frames.is_empty()


## Run until the end, a wait or a mistake.
func resume() -> void:
	wait = Wait.NONE
	var steps := 0
	while not _frames.is_empty():
		steps += 1
		if steps > STEP_LIMIT:
			_fail("ran %d steps without a pause: an endless loop?" % STEP_LIMIT)
			return
		_step()
		if wait != Wait.NONE:
			if no_waits:
				_fail("a condition cannot wait (sleep, blocking dialogs)")
			return


## The line the run is at, for messages.
func line() -> int:
	if _frames.is_empty():
		return 0
	var f := _frames[-1]
	var code: ScriptCode = f[0]
	var at: int = f[2]
	return code.lines[clampi(at - 1, 0, code.lines.size() - 1)]


## Run [param code]'s top level (or [param fn]) to its end at once and give back what it
## returned; null on a wait or mistake (see the run's [member error]).
static func evaluate(
	code: ScriptCode,
	host: ScriptHost,
	p_label: String,
	p_globals: Dictionary,
	p_context := {},
	fn: ScriptFunction = null,
	args: Array = []
) -> ScriptRun:
	var run := ScriptRun.new(code, host, p_label, p_globals, fn, args)
	run.context = p_context
	run.no_waits = true
	if run.error == "":
		run.resume()
	return run


func _enter(fn: ScriptFunction, args: Array) -> void:
	if _frames.size() >= DEPTH_LIMIT:
		_fail("calls went %d deep: a function that calls itself without end?" % DEPTH_LIMIT)
		return
	var locals := []
	locals.resize(maxi(fn.locals, fn.params.size()))
	for i in mini(args.size(), fn.params.size()):
		locals[i] = args[i]
	_frames.append([fn.code, fn, fn.entry, locals, args.size(), _stack.size()])


func _fail(message: String) -> void:
	if error == "":
		error = "line %d: %s" % [line(), message]
	_frames.clear()
	_stack.clear()
	wait = Wait.NONE


func _pop() -> Variant:
	return _stack.pop_back()


func _step() -> void:
	var f := _frames[-1]
	var code: ScriptCode = f[0]
	var at: int = f[2]
	f[2] = at + 1
	var op: int = code.ops[at * 3]
	var a: int = code.ops[at * 3 + 1]
	var b: int = code.ops[at * 3 + 2]
	match op:
		ScriptCode.Op.CONST:
			_stack.append(code.consts[a])
		ScriptCode.Op.POP:
			_stack.pop_back()
		ScriptCode.Op.DUP:
			_stack.append(_stack[-1])
		ScriptCode.Op.DUP2:
			_stack.append_array([_stack[-2], _stack[-1]])
		ScriptCode.Op.LOAD_LOCAL:
			_stack.append((f[3] as Array)[a])
		ScriptCode.Op.STORE_LOCAL:
			(f[3] as Array)[a] = _stack[-1]
		ScriptCode.Op.LOAD_GLOBAL:
			_stack.append(globals.get(code.consts[a]))
		ScriptCode.Op.STORE_GLOBAL:
			globals[code.consts[a]] = _stack[-1]
		ScriptCode.Op.LOAD_HOST:
			var name: String = code.consts[a]
			_stack.append(context[name] if context.has(name) else _host.value(self, name))
		ScriptCode.Op.JUMP:
			f[2] = a
		ScriptCode.Op.JUMP_FALSE:
			if not ScriptValues.truthy(_pop()):
				f[2] = a
		ScriptCode.Op.JUMP_TRUE:
			if ScriptValues.truthy(_pop()):
				f[2] = a
		ScriptCode.Op.ARG_GIVEN:
			_stack.append((f[4] as int) > a)
		ScriptCode.Op.RETURN:
			var v: Variant = _pop()
			var base: int = f[5]
			_stack.resize(base)
			_frames.pop_back()
			if _frames.is_empty():
				result = v
			else:
				_stack.append(v)
		ScriptCode.Op.CALL:
			var fname: String = code.consts[a]
			_call(fname, b)
		_:
			_data_step(op, a, b, code, f)


func _data_step(op: int, a: int, b: int, code: ScriptCode, f: Array) -> void:
	var out: Variant = null
	var key: String = code.consts[a] if a < code.consts.size() and code.consts[a] is String else ""
	match op:
		ScriptCode.Op.GET_MEMBER:
			out = ScriptValues.get_member(_pop(), key)
		ScriptCode.Op.SET_MEMBER:
			var v: Variant = _pop()
			out = ScriptValues.set_member(_pop(), key, v)
		ScriptCode.Op.GET_INDEX:
			var i: Variant = _pop()
			out = ScriptValues.get_index(_pop(), i)
		ScriptCode.Op.SET_INDEX:
			var v: Variant = _pop()
			var i: Variant = _pop()
			out = ScriptValues.set_index(_pop(), i, v)
		ScriptCode.Op.BINARY:
			var right: Variant = _pop()
			out = ScriptValues.binary(ScriptExpressions.BINARY_OPS[a], _pop(), right)
		ScriptCode.Op.UNARY:
			out = ScriptValues.unary(ScriptExpressions.UNARY_OPS[a], _pop())
		ScriptCode.Op.CALL_METHOD:
			var args := _stack.slice(_stack.size() - b)
			_stack.resize(_stack.size() - b)
			out = ScriptValues.call_method(self, _pop(), key, args)
		ScriptCode.Op.MAKE_ARRAY:
			out = _stack.slice(_stack.size() - a)
			_stack.resize(_stack.size() - a)
		ScriptCode.Op.MAKE_OBJECT:
			var keys: Array = code.consts[a]
			var values := _stack.slice(_stack.size() - b)
			_stack.resize(_stack.size() - b)
			var o := {}
			for i in b:
				o[keys[i]] = values[i]
			out = o
		ScriptCode.Op.ITER_START:
			out = ScriptValues.iterator(_pop(), a == 1)
		ScriptCode.Op.ITER_NEXT:
			var it: Array = _stack[-1]
			var index: int = it[1]
			if index >= (it[0] as Array).size():
				_stack.pop_back()
				f[2] = a
				return
			it[1] = index + 1
			(f[3] as Array)[b] = (it[0] as Array)[index]
			return
	if out is ScriptValues.Failure:
		_fail((out as ScriptValues.Failure).message)
		return
	_stack.append(out)


func _call(name: String, argc: int) -> void:
	var args := _stack.slice(_stack.size() - argc)
	_stack.resize(_stack.size() - argc)
	var code: ScriptCode = _frames[-1][0]
	var fn := code.find_function(name)
	if fn:
		_enter(fn, args)
		return
	var out: Variant = _host.call_function(self, name, args)
	if out is ScriptValues.Failure:
		_fail((out as ScriptValues.Failure).message)
		return
	_stack.append(out)

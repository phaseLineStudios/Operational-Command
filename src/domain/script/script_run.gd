class_name ScriptRun
extends RefCounted
## One run of a [ScriptProgram]: its locals and where it is. A run stops at a wait
## (sleep, a blocking dialog) and goes on from the next statement when [method resume]
## is called again.

## What a stopped run waits for.
enum Wait { NONE, MISSION_TIME, REAL_TIME, DIALOG }

## Who owns the run, for messages, e.g. "trigger bridge_captured (on_activate)".
var label: String
var wait: Wait = Wait.NONE
## The time a timed wait ends on its clock.
var wait_until_s: float = 0.0
## The dialog a DIALOG wait is for.
var wait_dialog: RefCounted = null
## Outside names (trigger context, globals) read by [method values]; locals win.
var context: Dictionary = {}

var _program: ScriptProgram
var _locals: Dictionary = {}
var _frames: Array = []  # [statements: Array, next index: int] pairs, innermost last


func _init(program: ScriptProgram, p_label: String, p_context: Dictionary) -> void:
	_program = program
	label = p_label
	context = p_context
	_frames.append([program.statements, 0])


## True once every statement has run.
func is_done() -> bool:
	return _frames.is_empty()


## Run statements against [param api] until the end or a wait. The api asks for a wait by
## setting [member wait] on this run while a statement executes.
func resume(api: Object) -> void:
	wait = Wait.NONE
	wait_dialog = null
	while not _frames.is_empty() and wait == Wait.NONE:
		var frame: Array = _frames.back()
		var block: Array = frame[0]
		var index: int = frame[1]
		if index >= block.size():
			_frames.pop_back()
			continue
		frame[1] = index + 1
		_execute(block[index] as ScriptProgram.Statement, api)


## Evaluate [param program] as a condition: every statement must be truthy. A statement that
## is not an expression, or fails, counts as false.
static func check(program: ScriptProgram, api: Object, context: Dictionary) -> bool:
	var run := ScriptRun.new(program, "", context)
	for s: ScriptProgram.Statement in program.statements:
		if s.kind != ScriptProgram.Kind.EXPRESSION or s.expression == null:
			return false
		var v: Variant = s.expression.execute(run.values(), api, false)
		if s.expression.has_execute_failed() or not ScriptRun.truthy(v):
			return false
	return true


## GDScript truthiness: null, false, 0, "" and empty containers are false.
static func truthy(v: Variant) -> bool:
	if v:
		return true
	return false


## Input values for the program's [member ScriptProgram.inputs].
func values() -> Array:
	var out := []
	for n in _program.inputs:
		out.append(_locals[n] if _locals.has(n) else context.get(n))
	return out


func _execute(s: ScriptProgram.Statement, api: Object) -> void:
	match s.kind:
		ScriptProgram.Kind.IF:
			for i in s.conditions.size():
				if ScriptRun.truthy(_eval(s.conditions[i], s, api)):
					_frames.append([s.body[i], 0])
					return
			if s.body.size() > s.conditions.size():
				_frames.append([s.body.back(), 0])
		ScriptProgram.Kind.VAR, ScriptProgram.Kind.ASSIGN:
			_locals[s.name] = _eval(s.expression, s, api)
		_:
			_eval(s.expression, s, api)


func _eval(e: Expression, s: ScriptProgram.Statement, api: Object) -> Variant:
	if e == null:
		return null
	var v: Variant = e.execute(values(), api, false)
	if e.has_execute_failed():
		Log.warn("script", "%s line %d: %s" % [label, s.line, e.get_error_text()])
		return null
	return v

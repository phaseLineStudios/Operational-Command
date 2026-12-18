class_name ScriptCode
extends RefCounted
## A compiled script: instructions of three ints each (op, a, b), the line each comes from,
## constants, and the script's functions. Made by [ScriptCompiler], run by [ScriptRun].

## Instructions; see [ScriptCompiler] for what each does.
enum Op {
	CONST,
	POP,
	DUP,
	DUP2,
	LOAD_LOCAL,
	STORE_LOCAL,
	LOAD_GLOBAL,
	STORE_GLOBAL,
	LOAD_HOST,
	GET_MEMBER,
	SET_MEMBER,
	GET_INDEX,
	SET_INDEX,
	BINARY,
	UNARY,
	JUMP,
	JUMP_FALSE,
	JUMP_TRUE,
	CALL,
	CALL_METHOD,
	RETURN,
	MAKE_ARRAY,
	MAKE_OBJECT,
	ITER_START,
	ITER_NEXT,
	ARG_GIVEN,
}

## [op, a, b] per instruction.
var ops := PackedInt32Array()
## The source line of each instruction.
var lines := PackedInt32Array()
var consts: Array = []
## The top level, run when the script starts.
var main := ScriptFunction.new()
## The script's own functions by name.
var functions: Dictionary[String, ScriptFunction] = {}
## Names the top level declares with let / const when they are globals (the mission script).
var globals: Array[String] = []
## The [member globals] declared with const.
var global_consts: Array[String] = []
## Everything wrong, "line N: message"; a script with problems does not run.
var problems: PackedStringArray = []
## Where each problem is: [line, column, message].
var problem_places: Array[Array] = []
## A library (the mission script) whose functions and globals this code may use.
var library: ScriptCode
## Statements at the top level (functions not counted).
var top_statements := 0


## True when the top level does nothing (it may still hold functions).
func is_empty() -> bool:
	return top_statements == 0


## The function [param name], here or in the [member library]; null if there is none.
func find_function(name: String) -> ScriptFunction:
	if functions.has(name):
		return functions[name]
	return library.find_function(name) if library else null


## Add [param v] to the constants once; its index.
func constant(v: Variant) -> int:
	for i in consts.size():
		if typeof(consts[i]) == typeof(v) and consts[i] == v:
			return i
	consts.append(v)
	return consts.size() - 1

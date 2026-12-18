class_name ScriptNode
extends RefCounted
## One node of a parsed script: a statement or an expression. Which fields are used depends
## on [member kind]; see [ScriptParser].

## What the node is.
enum Kind {
	# statements
	LET,
	EXPR,
	IF,
	WHILE,
	FOR,
	FOR_OF,
	FOR_IN,
	BREAK,
	CONTINUE,
	RETURN,
	BLOCK,
	FUNCTION,
	# expressions
	LITERAL,
	NAME,
	ARRAY,
	OBJECT,
	MEMBER,
	INDEX,
	CALL,
	BINARY,
	LOGICAL,
	UNARY,
	TERNARY,
	ASSIGN,
	UPDATE,
}

var kind: Kind
## Operator, e.g. "+", "&&", "+=", "++".
var op := ""
## Variable, member or function name.
var name := ""
## A literal's value.
var value: Variant = null
var a: ScriptNode
var b: ScriptNode
var c: ScriptNode
var d: ScriptNode
## Block statements, call arguments, list items, object values, parameter defaults.
var list: Array[ScriptNode] = []
## Object keys, function parameters.
var names: Array[String] = []
## const for LET, prefix for UPDATE.
var flag := false
var line := 0
var col := 0


func _init(p_kind: Kind, at: ScriptToken) -> void:
	kind = p_kind
	if at:
		line = at.line
		col = at.col

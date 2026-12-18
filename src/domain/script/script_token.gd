class_name ScriptToken
extends RefCounted
## One token of a script: what it is, its text, its value and where it starts.

var type: ScriptLexer.Type
## As written (a string's text without quotes and escapes resolved).
var text: String
## The number or string; the text for names, keywords and punctuation.
var value: Variant
var line: int
var col: int


func _init(
	p_type: ScriptLexer.Type, p_text: String, p_value: Variant, p_line: int, p_col: int
) -> void:
	type = p_type
	text = p_text
	value = p_value
	line = p_line
	col = p_col


## True if this is the punctuation or keyword [param what].
func is_op(what: String) -> bool:
	return (type == ScriptLexer.Type.PUNCT or type == ScriptLexer.Type.KEYWORD) and text == what

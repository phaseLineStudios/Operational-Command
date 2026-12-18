class_name ScriptTokenReader
extends RefCounted
## Walks a token list for [ScriptParser] and keeps its first mistake.

## The first mistake, empty when none; where it is.
var error := ""
var error_line := 0
var error_col := 0

var _tokens: Array[ScriptToken]
var _i := 0


func _peek(ahead := 0) -> ScriptToken:
	return _tokens[mini(_i + ahead, _tokens.size() - 1)]


func _next() -> ScriptToken:
	var t := _peek()
	_i = mini(_i + 1, _tokens.size() - 1)
	return t


func _at_end() -> bool:
	return _peek().type == ScriptLexer.Type.END


func _expect(what: String, message: String) -> ScriptToken:
	var t := _peek()
	if not t.is_op(what):
		_fail("expected %s, found %s" % [message, _describe(t)])
		return t
	_i += 1
	return t


# A name; with [param any_word], keywords too (fields may be called "in" or "for").
func _name(message: String, any_word := false) -> String:
	var t := _peek()
	var ok := t.type == ScriptLexer.Type.NAME or (any_word and t.type == ScriptLexer.Type.KEYWORD)
	if not ok:
		_fail("expected %s, found %s" % [message, _describe(t)])
		return ""
	_i += 1
	return t.text


static func _describe(t: ScriptToken) -> String:
	match t.type:
		ScriptLexer.Type.END:
			return "the end of the script"
		ScriptLexer.Type.STRING:
			return 'the text "%s"' % t.text
	return "'%s'" % t.text


func _fail(message: String) -> void:
	_fail_at(_peek(), message)


func _fail_at(t: ScriptToken, message: String) -> void:
	if error != "":
		return
	error = message
	error_line = t.line
	error_col = t.col
	_i = _tokens.size() - 1

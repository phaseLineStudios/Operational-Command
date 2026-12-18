class_name ScriptLexer
extends RefCounted
## Splits script source into tokens: names, keywords, numbers, strings, punctuation. Comments
## ([code]//[/code] to the end of the line, [code]/* */[/code]) and white space are dropped.

## What a token is.
enum Type { NAME, KEYWORD, NUMBER, STRING, PUNCT, END }

## Words with a meaning of their own; not usable as names.
const KEYWORDS: Array[String] = [
	"let",
	"const",
	"function",
	"return",
	"if",
	"else",
	"while",
	"for",
	"of",
	"in",
	"break",
	"continue",
	"true",
	"false",
	"null",
]
## Punctuation, longest first so ">=" wins over ">".
const PUNCTS: Array[String] = [
	"===",
	"!==",
	"**",
	"==",
	"!=",
	"<=",
	">=",
	"&&",
	"||",
	"++",
	"--",
	"+=",
	"-=",
	"*=",
	"/=",
	"%=",
	"+",
	"-",
	"*",
	"/",
	"%",
	"<",
	">",
	"=",
	"!",
	"?",
	":",
	".",
	",",
	";",
	"(",
	")",
	"[",
	"]",
	"{",
	"}",
]
const _ESCAPES := {"n": "\n", "t": "\t", "\\": "\\", '"': '"', "'": "'", "0": ""}

## The tokens, ending with one of type [constant Type.END].
var tokens: Array[ScriptToken] = []
## The first problem met, "" if none; its place is [member error_line] / [member error_col].
var error := ""
var error_line := 0
var error_col := 0

var _src: String
var _i := 0
var _line := 1
var _line_start := 0


func _init(source: String) -> void:
	_src = source
	while error == "":
		_skip_blank()
		if _i >= _src.length():
			break
		_next_token()
	tokens.append(ScriptToken.new(Type.END, "", null, _line, _i - _line_start + 1))


func _next_token() -> void:
	var c := _src[_i]
	var col := _i - _line_start + 1
	if _is_name_start(c):
		var start := _i
		while _i < _src.length() and _is_name_part(_src[_i]):
			_i += 1
		var word := _src.substr(start, _i - start)
		var kind := Type.KEYWORD if word in KEYWORDS else Type.NAME
		tokens.append(ScriptToken.new(kind, word, word, _line, col))
	elif c.is_valid_int() or (c == "." and _peek(1).is_valid_int()):
		_number(col)
	elif c == '"' or c == "'":
		_string(c, col)
	else:
		for p in PUNCTS:
			if _src.substr(_i, p.length()) == p:
				tokens.append(ScriptToken.new(Type.PUNCT, p, p, _line, col))
				_i += p.length()
				return
		_fail("unexpected '%s'" % c, _line, col)


func _number(col: int) -> void:
	var start := _i
	while _i < _src.length() and (_src[_i].is_valid_int() or _src[_i] == "_"):
		_i += 1
	var is_float := false
	if _i < _src.length() and _src[_i] == "." and _peek(1).is_valid_int():
		is_float = true
		_i += 1
		while _i < _src.length() and _src[_i].is_valid_int():
			_i += 1
	var text := _src.substr(start, _i - start).replace("_", "")
	var value: Variant = text.to_float() if is_float else text.to_int()
	tokens.append(ScriptToken.new(Type.NUMBER, text, value, _line, col))


func _string(quote: String, col: int) -> void:
	var line := _line
	_i += 1
	var out := ""
	while _i < _src.length() and _src[_i] != quote:
		var c := _src[_i]
		if c == "\n":
			_fail("text not closed: add %s" % quote, line, col)
			return
		if c == "\\" and _i + 1 < _src.length():
			var e := _src[_i + 1]
			out += _ESCAPES.get(e, e) if e != "0" else char(0)
			_i += 2
			continue
		out += c
		_i += 1
	if _i >= _src.length():
		_fail("text not closed: add %s" % quote, line, col)
		return
	_i += 1
	tokens.append(ScriptToken.new(Type.STRING, out, out, line, col))


func _skip_blank() -> void:
	while _i < _src.length():
		var c := _src[_i]
		if c == "\n":
			_i += 1
			_line += 1
			_line_start = _i
		elif c == " " or c == "\t" or c == "\r":
			_i += 1
		elif c == "/" and _peek(1) == "/":
			while _i < _src.length() and _src[_i] != "\n":
				_i += 1
		elif c == "/" and _peek(1) == "*":
			var line := _line
			var col := _i - _line_start + 1
			_i += 2
			while _i < _src.length() and not (_src[_i] == "*" and _peek(1) == "/"):
				if _src[_i] == "\n":
					_line += 1
					_line_start = _i + 1
				_i += 1
			if _i >= _src.length():
				_fail("comment not closed: add */", line, col)
				return
			_i += 2
		else:
			return


func _peek(ahead: int) -> String:
	var at := _i + ahead
	return _src[at] if at < _src.length() else ""


func _fail(message: String, line: int, col: int) -> void:
	error = message
	error_line = line
	error_col = col
	_i = _src.length()


static func _is_name_start(c: String) -> bool:
	return c == "_" or c == "$" or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z")


static func _is_name_part(c: String) -> bool:
	return _is_name_start(c) or c.is_valid_int()

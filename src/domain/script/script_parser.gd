class_name ScriptParser
extends ScriptTokenReader
## Parses tokens into a tree of [ScriptNode]s: statements, then expressions by precedence.
## Semicolons are optional. Stops at the first mistake, kept in [member error].

## Binary operators by precedence, loosest first; [code]**[/code] binds right.
const LEVELS: Array[Array] = [
	["||"],
	["&&"],
	["==", "!=", "===", "!=="],
	["<", ">", "<=", ">=", "in"],
	["+", "-"],
	["*", "/", "%"],
	["**"],
]
const ASSIGN_OPS: Array[String] = ["=", "+=", "-=", "*=", "/=", "%="]

## The script's statements (a BLOCK node).
var program: ScriptNode


func _init(source: String) -> void:
	var lexer := ScriptLexer.new(source)
	if lexer.error != "":
		error = lexer.error
		error_line = lexer.error_line
		error_col = lexer.error_col
		program = ScriptNode.new(ScriptNode.Kind.BLOCK, null)
		return
	_tokens = lexer.tokens
	program = ScriptNode.new(ScriptNode.Kind.BLOCK, _tokens[0])
	while error == "" and not _at_end():
		var s := _statement()
		if s:
			program.list.append(s)


#region Statements


func _statement() -> ScriptNode:
	var t := _peek()
	if t.is_op(";"):
		_i += 1
		return null
	if t.is_op("{"):
		return _block()
	if t.type == ScriptLexer.Type.KEYWORD:
		match t.text:
			"let", "const":
				var s := _let()
				_semicolon()
				return s
			"function":
				return _function()
			"if":
				return _if()
			"while":
				return _while()
			"for":
				return _for()
			"break", "continue":
				_i += 1
				var kind := ScriptNode.Kind.BREAK if t.text == "break" else ScriptNode.Kind.CONTINUE
				_semicolon()
				return ScriptNode.new(kind, t)
			"return":
				return _return()
	var e := ScriptNode.new(ScriptNode.Kind.EXPR, t)
	e.a = _expression()
	_semicolon()
	return e


func _block() -> ScriptNode:
	var open := _expect("{", "a block starts with {")
	var block := ScriptNode.new(ScriptNode.Kind.BLOCK, open)
	while error == "" and not _peek().is_op("}"):
		if _at_end():
			_fail_at(open, "{ not closed: add }")
			return block
		var s := _statement()
		if s:
			block.list.append(s)
	_i += 1
	return block


func _let() -> ScriptNode:
	var t := _next()
	var s := ScriptNode.new(ScriptNode.Kind.LET, t)
	s.flag = t.text == "const"
	s.name = _name("a variable name after %s" % t.text)
	if _peek().is_op("="):
		_i += 1
		s.a = _expression()
	elif s.flag:
		_fail("a const needs a value: const %s = ..." % s.name)
	return s


func _function() -> ScriptNode:
	var s := ScriptNode.new(ScriptNode.Kind.FUNCTION, _next())
	s.name = _name("a function name after function")
	_expect("(", "( after the function name")
	while error == "" and not _peek().is_op(")"):
		s.names.append(_name("a parameter name"))
		var default: ScriptNode = null
		if _peek().is_op("="):
			_i += 1
			default = _expression()
		s.list.append(default)
		if not _peek().is_op(")"):
			_expect(",", ", between parameters")
	_i += 1
	s.a = _block()
	return s


func _if() -> ScriptNode:
	var s := ScriptNode.new(ScriptNode.Kind.IF, _next())
	s.a = _condition()
	s.b = _body()
	if _peek().is_op("else"):
		_i += 1
		s.c = _if() if _peek().is_op("if") else _body()
	return s


func _while() -> ScriptNode:
	var s := ScriptNode.new(ScriptNode.Kind.WHILE, _next())
	s.a = _condition()
	s.b = _body()
	return s


func _for() -> ScriptNode:
	var t := _next()
	_expect("(", "( after for")
	var ahead := _peek(1) if _peek().is_op("let") or _peek().is_op("const") else null
	if (
		ahead
		and ahead.type == ScriptLexer.Type.NAME
		and (_peek(2).is_op("of") or _peek(2).is_op("in"))
	):
		_i += 1
		var s := ScriptNode.new(ScriptNode.Kind.FOR_OF, t)
		s.name = _next().text
		if _next().text == "in":
			s.kind = ScriptNode.Kind.FOR_IN
		s.a = _expression()
		_expect(")", ") after the for")
		s.b = _body()
		return s
	var s := ScriptNode.new(ScriptNode.Kind.FOR, t)
	if not _peek().is_op(";"):
		s.a = _let() if _peek().is_op("let") else _expression_statement()
	_expect(";", "; after the for's start")
	if not _peek().is_op(";"):
		s.b = _expression()
	_expect(";", "; after the for's condition")
	if not _peek().is_op(")"):
		s.c = _expression_statement()
	_expect(")", ") after the for")
	s.d = _body()
	return s


func _return() -> ScriptNode:
	var t := _next()
	var s := ScriptNode.new(ScriptNode.Kind.RETURN, t)
	var after := _peek()
	if after.line == t.line and not after.is_op(";") and not after.is_op("}") and not _at_end():
		s.a = _expression()
	_semicolon()
	return s


func _condition() -> ScriptNode:
	_expect("(", "( before the condition")
	var e := _expression()
	_expect(")", ") after the condition")
	return e


# A loop or if body: a block, or a single statement.
func _body() -> ScriptNode:
	if _peek().is_op("{"):
		return _block()
	var block := ScriptNode.new(ScriptNode.Kind.BLOCK, _peek())
	var s := _statement()
	if s:
		block.list.append(s)
	return block


func _expression_statement() -> ScriptNode:
	var s := ScriptNode.new(ScriptNode.Kind.EXPR, _peek())
	s.a = _expression()
	return s


func _semicolon() -> void:
	if _peek().is_op(";"):
		_i += 1


#endregion
#region Expressions


func _expression() -> ScriptNode:
	var target := _ternary()
	var t := _peek()
	if t.type == ScriptLexer.Type.PUNCT and t.text in ASSIGN_OPS:
		if target.kind not in [ScriptNode.Kind.NAME, ScriptNode.Kind.MEMBER, ScriptNode.Kind.INDEX]:
			_fail("only a variable, field or item can be assigned to")
			return target
		_i += 1
		var e := ScriptNode.new(ScriptNode.Kind.ASSIGN, t)
		e.op = t.text
		e.a = target
		e.b = _expression()
		return e
	return target


func _ternary() -> ScriptNode:
	var cond := _binary(0)
	if not _peek().is_op("?"):
		return cond
	var e := ScriptNode.new(ScriptNode.Kind.TERNARY, _next())
	e.a = cond
	e.b = _expression()
	_expect(":", ": in the ? : choice")
	e.c = _expression()
	return e


func _binary(level: int) -> ScriptNode:
	if level >= LEVELS.size():
		return _unary()
	var left := _binary(level + 1)
	while error == "" and _peek().text in LEVELS[level] and _peek().type != ScriptLexer.Type.STRING:
		var t := _next()
		var e := ScriptNode.new(_binary_kind(t.text), t)
		e.op = t.text
		e.a = left
		e.b = _binary(level if t.text == "**" else level + 1)
		left = e
	return left


static func _binary_kind(op: String) -> ScriptNode.Kind:
	return ScriptNode.Kind.LOGICAL if op == "&&" or op == "||" else ScriptNode.Kind.BINARY


func _unary() -> ScriptNode:
	var t := _peek()
	if t.is_op("!") or t.is_op("-") or t.is_op("+"):
		_i += 1
		var e := ScriptNode.new(ScriptNode.Kind.UNARY, t)
		e.op = t.text
		e.a = _unary()
		return e
	if t.is_op("++") or t.is_op("--"):
		_i += 1
		var u := ScriptNode.new(ScriptNode.Kind.UPDATE, t)
		u.op = t.text
		u.flag = true
		u.a = _target(_unary())
		return u
	var e := _postfix(_primary())
	if _peek().is_op("++") or _peek().is_op("--"):
		var u := ScriptNode.new(ScriptNode.Kind.UPDATE, _peek())
		u.op = _next().text
		u.a = _target(e)
		return u
	return e


func _target(e: ScriptNode) -> ScriptNode:
	if e.kind not in [ScriptNode.Kind.NAME, ScriptNode.Kind.MEMBER, ScriptNode.Kind.INDEX]:
		_fail("++ and -- work on a variable, field or item")
	return e


func _postfix(e: ScriptNode) -> ScriptNode:
	while error == "":
		var t := _peek()
		if t.is_op("."):
			_i += 1
			var m := ScriptNode.new(ScriptNode.Kind.MEMBER, t)
			m.a = e
			m.name = _name("a field name after .", true)
			e = m
		elif t.is_op("["):
			_i += 1
			var x := ScriptNode.new(ScriptNode.Kind.INDEX, t)
			x.a = e
			x.b = _expression()
			_expect("]", "] after the index")
			e = x
		elif t.is_op("("):
			_i += 1
			var call := ScriptNode.new(ScriptNode.Kind.CALL, t)
			call.a = e
			call.list = _items(")")
			e = call
		else:
			return e
	return e


func _primary() -> ScriptNode:
	var t := _next()
	match t.type:
		ScriptLexer.Type.NUMBER, ScriptLexer.Type.STRING:
			return _literal(t, t.value)
		ScriptLexer.Type.NAME:
			var n := ScriptNode.new(ScriptNode.Kind.NAME, t)
			n.name = t.text
			return n
		ScriptLexer.Type.KEYWORD:
			if t.text in ["true", "false", "null"]:
				return _literal(t, {"true": true, "false": false, "null": null}[t.text])
	if t.is_op("("):
		var e := _expression()
		_expect(")", ") to close (")
		return e
	if t.is_op("["):
		var list := ScriptNode.new(ScriptNode.Kind.ARRAY, t)
		list.list = _items("]")
		return list
	if t.is_op("{"):
		return _object(t)
	_fail_at(t, "expected a value, found %s" % _describe(t))
	return _literal(t, null)


func _object(open: ScriptToken) -> ScriptNode:
	var o := ScriptNode.new(ScriptNode.Kind.OBJECT, open)
	while error == "" and not _peek().is_op("}"):
		var k := _next()
		if k.type not in [ScriptLexer.Type.NAME, ScriptLexer.Type.STRING, ScriptLexer.Type.KEYWORD]:
			_fail_at(k, "expected a key in the { } object")
			return o
		o.names.append(k.text)
		_expect(":", ": after the key")
		o.list.append(_expression())
		if not _peek().is_op("}"):
			_expect(",", ", between the object's entries")
	_i += 1
	return o


# Comma-separated expressions up to [param close]; a trailing comma is fine.
func _items(close: String) -> Array[ScriptNode]:
	var out: Array[ScriptNode] = []
	while error == "" and not _peek().is_op(close):
		if _at_end():
			_fail("%s missing" % close)
			return out
		out.append(_expression())
		if not _peek().is_op(close):
			_expect(",", ", between items")
	_i += 1
	return out


func _literal(t: ScriptToken, v: Variant) -> ScriptNode:
	var n := ScriptNode.new(ScriptNode.Kind.LITERAL, t)
	n.value = v
	return n

#endregion

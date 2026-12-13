class_name ScriptProgram
extends RefCounted
## A trigger script, parsed once: statements, `var` / assignment, `if` / `elif` / `else`
## blocks by indentation, `#` comments, `;` between statements, and expressions in Godot's
## [Expression] syntax. Statements may run over several lines inside brackets or after an
## operator.
##
## Every expression is checked when the program is built: its syntax, every function it
## calls (only [param functions] and a few built-ins), and every bare name it reads (only
## script locals and [param names]). Anything wrong lands in [member problems], with
## its line, and that statement does nothing when run.

## What one statement does.
enum Kind { EXPRESSION, VAR, ASSIGN, IF }

## Built-in functions and constructors scripts may call.
const BUILTINS: Array[String] = [
	"str",
	"int",
	"float",
	"bool",
	"abs",
	"min",
	"max",
	"clamp",
	"clampf",
	"clampi",
	"round",
	"floor",
	"ceil",
	"sqrt",
	"pow",
	"lerp",
	"randf",
	"randi",
	"randf_range",
	"randi_range",
	"print",
	"len",
	"Vector2",
	"Vector3",
	"Color",
	"Rect2",
	"Array",
	"Dictionary",
	"String",
]
## Words that are not names.
const KEYWORDS: Array[String] = [
	"and",
	"or",
	"not",
	"in",
	"if",
	"else",
	"true",
	"false",
	"null",
	"PI",
	"TAU",
	"INF",
	"NAN",
]
const _OPERATORS: Array[String] = [
	"+", "-", "*", "/", "%", "=", "<", ">", "!", ",", ".", "&", "|", "(", "[", "{"
]
const _WORD_OPERATORS: Array[String] = ["and", "or", "not", "in"]


## One parsed statement. [member body] holds an IF's branches: [member conditions][i]
## guards [member body][i]; a trailing extra body is the else.
class Statement:
	extends RefCounted
	var kind: Kind
	var line: int
	## A local's name for VAR / ASSIGN.
	var name: String = ""
	## The compiled expression; null if it had a problem.
	var expression: Expression
	var source: String = ""
	var conditions: Array[Expression] = []
	var body: Array = []


## The statements at the top level.
var statements: Array[Statement] = []
## "line N: what is wrong", one per problem found.
var problems: PackedStringArray = []
## Names an expression may read, in input order: locals, then [param names].
var inputs: PackedStringArray = []

var _functions: Dictionary[String, bool] = {}
var _known: Dictionary[String, bool] = {}


## Parse [param source]. [param functions] are the callable API names; [param names] the
## outside names expressions may read (trigger context, globals).
func _init(source: String, functions: PackedStringArray, names: PackedStringArray) -> void:
	for f in functions:
		_functions[f] = true
	for f in BUILTINS:
		_functions[f] = true
	var lines := ScriptProgram.split(source)
	var locals := PackedStringArray()
	for l in lines:
		var m := _var_name(l.code)
		if m != "" and m not in locals:
			locals.append(m)
	inputs = locals.duplicate()
	for n in names:
		if n not in inputs:
			inputs.append(n)
	for n in inputs:
		_known[n] = true
	var at := [0]
	statements = _block(lines, at, -1)


## True if the program has nothing to run.
func is_empty() -> bool:
	return statements.is_empty()


## One logical line of script: its indent level, text and first source line.
class Line:
	extends RefCounted
	var indent: int
	var code: String
	var line: int


## Split [param source] into logical lines: comments dropped, `;` and newlines end a
## statement unless inside brackets or strings, or after an operator.
static func split(source: String) -> Array[Line]:
	var out: Array[Line] = []
	var src := source.replace("\r\n", "\n").replace("\r", "\n")
	var current := ""
	var depth := 0
	var quote := ""
	var indent := 0
	var line_no := 1
	var start_line := 1
	var at_line_start := true
	var i := 0
	while i < src.length():
		var c := src[i]
		if at_line_start:
			var spaces := 0
			while i < src.length() and (src[i] == " " or src[i] == "\t"):
				spaces += 4 if src[i] == "\t" else 1
				i += 1
			at_line_start = false
			if current.strip_edges() == "":
				indent = spaces / 4
				start_line = line_no
			continue
		if quote != "":
			current += c
			if c == "\\" and i + 1 < src.length():
				current += src[i + 1]
				i += 1
			elif c == quote:
				quote = ""
		elif c == '"' or c == "'":
			quote = c
			current += c
		elif c == "#":
			while i + 1 < src.length() and src[i + 1] != "\n":
				i += 1
		elif c == "(" or c == "[" or c == "{":
			depth += 1
			current += c
		elif c == ")" or c == "]" or c == "}":
			depth -= 1
			current += c
		elif c == ";" and depth <= 0:
			_emit(out, current, indent, start_line)
			current = ""
			start_line = line_no
		elif c == "\n":
			line_no += 1
			at_line_start = true
			if depth > 0 or _continues(current):
				current += " "
			else:
				_emit(out, current, indent, start_line)
				current = ""
		else:
			current += c
		i += 1
	_emit(out, current, indent, start_line)
	return out


## The statements of the block whose header has indent [param parent]; [param at] is the
## position in [param lines], moved past the block.
func _block(lines: Array[Line], at: Array, parent: int) -> Array[Statement]:
	var out: Array[Statement] = []
	var level := -1
	while at[0] < lines.size():
		var l := lines[at[0]]
		if l.indent <= parent:
			break
		if level < 0:
			level = l.indent
		elif l.indent != level:
			if l.indent < level:
				break
			problems.append("line %d: unexpected indent" % l.line)
			at[0] += 1
			continue
		if l.code.begins_with("elif ") or l.code.begins_with("else"):
			problems.append("line %d: '%s' without an 'if'" % [l.line, l.code.get_slice(" ", 0)])
			at[0] += 1
			continue
		at[0] += 1
		if l.code.begins_with("if "):
			out.append(_if(l, lines, at))
		else:
			out.append(_simple(l))
	return out


func _if(head: Line, lines: Array[Line], at: Array) -> Statement:
	var s := Statement.new()
	s.kind = Kind.IF
	s.line = head.line
	s.conditions.append(_header(head, "if "))
	s.body.append(_block(lines, at, head.indent))
	while at[0] < lines.size() and lines[at[0]].indent == head.indent:
		var l := lines[at[0]]
		if l.code.begins_with("elif "):
			at[0] += 1
			s.conditions.append(_header(l, "elif "))
			s.body.append(_block(lines, at, head.indent))
		elif l.code == "else:":
			at[0] += 1
			s.body.append(_block(lines, at, head.indent))
			break
		else:
			break
	return s


func _header(l: Line, word: String) -> Expression:
	if not l.code.ends_with(":"):
		problems.append("line %d: '%s' needs a ':' at the end" % [l.line, word.strip_edges()])
		return null
	return _compile(l.code.trim_prefix(word).trim_suffix(":"), l.line)


func _simple(l: Line) -> Statement:
	var s := Statement.new()
	s.line = l.line
	s.source = l.code
	var name := _var_name(l.code)
	if name != "":
		s.kind = Kind.VAR
		s.name = name
		var rest := l.code.trim_prefix("var ").strip_edges().trim_prefix(name).strip_edges()
		if rest.begins_with(":") and not rest.begins_with(":="):
			rest = rest.substr(rest.find("=")) if rest.contains("=") else ""
		rest = rest.trim_prefix(":=").trim_prefix("=").strip_edges()
		s.expression = _compile(rest, l.line) if rest != "" else null
		return s
	var assign := RegEx.create_from_string("^([A-Za-z_]\\w*)\\s*=(?!=)(.*)$").search(l.code)
	if assign:
		s.kind = Kind.ASSIGN
		s.name = assign.get_string(1)
		if not _known.has(s.name):
			problems.append("line %d: '%s' is not declared with var" % [l.line, s.name])
		s.expression = _compile(assign.get_string(2).strip_edges(), l.line)
		return s
	s.kind = Kind.EXPRESSION
	s.expression = _compile(l.code, l.line)
	return s


func _compile(src: String, line: int) -> Expression:
	if src == "":
		problems.append("line %d: missing expression" % line)
		return null
	var bad := _check_names(src)
	if bad != "":
		problems.append("line %d: %s" % [line, bad])
		return null
	var e := Expression.new()
	if e.parse(src, inputs) != OK:
		problems.append("line %d: %s" % [line, e.get_error_text()])
		return null
	return e


## The first unknown function or name in [param src], as a message; "" if none.
func _check_names(src: String) -> String:
	var bare := RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"|'(?:[^'\\\\]|\\\\.)*'").sub(
		src, '""', true
	)
	var words := RegEx.create_from_string("(\\.\\s*)?\\b([A-Za-z_]\\w*)\\b(\\s*\\()?")
	for m in words.search_all(bare):
		var w := m.get_string(2)
		if m.get_string(1) != "" or w in KEYWORDS or w[0].is_valid_int():
			continue
		if m.get_string(3) != "":
			if not _functions.has(w):
				return "unknown function '%s'" % w
		elif not _known.has(w) and not _functions.has(w):
			return "unknown name '%s'" % w
	return ""


static func _var_name(code: String) -> String:
	if not code.begins_with("var "):
		return ""
	var m := RegEx.create_from_string("^var\\s+([A-Za-z_]\\w*)").search(code)
	return m.get_string(1) if m else ""


static func _emit(out: Array[Line], code: String, indent: int, line: int) -> void:
	var c := code.strip_edges()
	if c == "":
		return
	var l := Line.new()
	l.indent = indent
	l.code = c
	l.line = line
	out.append(l)


static func _continues(code: String) -> bool:
	var c := code.strip_edges()
	if c == "":
		return false
	for op in _OPERATORS:
		if c.ends_with(op):
			return true
	var last := c.get_slice(" ", c.get_slice_count(" ") - 1)
	return last in _WORD_OPERATORS

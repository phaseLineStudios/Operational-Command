class_name ScriptField
extends VBoxContainer
## A box for scenario script code: colours, suggestions as you type, and mistakes marked
## while you type (the line turns red, hovering it says what is wrong, and they are listed
## under the box). The circled question mark opens the scripting help.

## The code changed (after a pause in typing, once it was checked).
signal checked(code: ScriptCode)

## Seconds of no typing before the code is checked.
const CHECK_DELAY_S := 0.4
const ERROR_LINE := Color(0.75, 0.12, 0.1, 0.35)
const KEYWORD := Color(0.55, 0.78, 1.0)
const TEXT := Color(0.95, 0.8, 0.5)
const COMMENT := Color(0.45, 0.5, 0.56)
const NUMBER := Color(0.7, 0.95, 0.72)
const FUNCTION := Color(0.88, 0.92, 1.0)
const BAD := Color(1.0, 0.45, 0.4)
const GOOD := Color(0.55, 0.85, 0.6)

var edit := CodeEdit.new()
## Compiles the code for checking: func(source: String) -> ScriptCode.
var check := Callable()
## What scripts can use, for suggestions and the help.
var host: ScriptHost

var _status := Label.new()
var _timer := Timer.new()
var _line_messages: Dictionary[int, String] = {}
var _names: PackedStringArray = []
var _members: PackedStringArray = []


## Show [param source]; [param p_host] gives suggestions and help, [param p_check] the
## mistakes.
func setup(source: String, p_host: ScriptHost, p_check: Callable) -> void:
	host = p_host
	check = p_check
	var top := HBoxContainer.new()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var help := Button.new()
	help.icon = EditorIcons.named("help-circle")
	help.flat = true
	help.tooltip_text = "Scripting help (F1 on a word opens its page)"
	help.pressed.connect(func() -> void: ScriptHelp.open(self, host))
	top.add_child(help)
	add_child(top)
	edit.text = source
	edit.custom_minimum_size = Vector2(420, maxf(edit.custom_minimum_size.y, 180))
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.gutters_draw_line_numbers = true
	edit.auto_brace_completion_enabled = true
	edit.indent_automatic = true
	edit.code_completion_enabled = true
	edit.code_completion_prefixes = ["."]
	edit.syntax_highlighter = highlighter()
	edit.text_changed.connect(_on_typed)
	edit.code_completion_requested.connect(_suggest)
	edit.gui_input.connect(_on_input)
	add_child(edit)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.theme_type_variation = &"DimLabel"
	add_child(_status)
	_timer.one_shot = true
	_timer.wait_time = CHECK_DELAY_S
	_timer.timeout.connect(run_check)
	add_child(_timer)
	_collect_names()
	run_check()


## The code as written.
func text() -> String:
	return edit.text


## Check the code now and mark its mistakes; gives the compiled code.
func run_check() -> ScriptCode:
	if not check.is_valid():
		return null
	var code: ScriptCode = check.call(edit.text)
	for line: int in _line_messages:
		if line < edit.get_line_count():
			edit.set_line_background_color(line, Color(0, 0, 0, 0))
	_line_messages.clear()
	for place in code.problem_places:
		var line: int = place[0] - 1
		var message: String = place[2]
		if line >= 0 and line < edit.get_line_count():
			edit.set_line_background_color(line, ERROR_LINE)
			_line_messages[line] = (
				_line_messages[line] + "\n" + message if _line_messages.has(line) else message
			)
	if code.problems.is_empty():
		_status.text = "No mistakes found."
		_status.add_theme_color_override(&"font_color", GOOD)
	else:
		var shown := code.problems.slice(0, 3)
		var more := code.problems.size() - shown.size()
		_status.text = "\n".join(shown)
		if more > 0:
			_status.text += "\n... and %d more" % more
		_status.add_theme_color_override(&"font_color", BAD)
	_collect_names(code)
	checked.emit(code)
	return code


## Colours for the language: keywords, text, numbers, comments, function calls.
static func highlighter() -> CodeHighlighter:
	var h := CodeHighlighter.new()
	for word in ScriptLexer.KEYWORDS:
		h.add_keyword_color(word, KEYWORD)
	h.number_color = NUMBER
	h.function_color = FUNCTION
	h.symbol_color = Color(0.75, 0.8, 0.88)
	h.member_variable_color = Color(0.8, 0.86, 0.95)
	h.add_color_region('"', '"', TEXT, true)
	h.add_color_region("'", "'", TEXT, true)
	h.add_color_region("//", "", COMMENT, true)
	h.add_color_region("/*", "*/", COMMENT)
	return h


func _on_typed() -> void:
	_timer.start()
	var word := _word_before_caret()
	if word.length() >= 2 or _after_dot():
		edit.request_code_completion()


func _suggest() -> void:
	var word := _word_before_caret()
	if _after_dot():
		for m in _members:
			if m.begins_with(word):
				edit.add_code_completion_option(CodeEdit.KIND_MEMBER, m, m)
	else:
		for n in _names:
			if n.begins_with(word):
				edit.add_code_completion_option(CodeEdit.KIND_FUNCTION, n, n)
	edit.update_code_completion_options(false)


# Names to suggest: keywords, everything the host offers, and the code's own functions and
# globals (the mission script's too).
func _collect_names(code: ScriptCode = null) -> void:
	var names := {}
	for word in ScriptLexer.KEYWORDS:
		names[word] = true
	if host:
		for n: String in host.docs:
			names[n] = true
		var members := {}
		for type: String in host.types:
			for d: ScriptDoc in host.types[type]:
				members[d.name] = true
		_members = PackedStringArray(members.keys())
		_members.sort()
	var c := code
	while c:
		for n: String in c.functions:
			names[n] = true
		for n in c.globals:
			names[n] = true
		c = c.library
	_names = PackedStringArray(names.keys())
	_names.sort()


func _word_before_caret() -> String:
	var line := edit.get_line(edit.get_caret_line()).substr(0, edit.get_caret_column())
	var m := RegEx.create_from_string("[A-Za-z0-9_$]*$").search(line)
	return m.get_string() if m else ""


# The whole word the caret is in or next to.
func _word_at_caret() -> String:
	var line := edit.get_line(edit.get_caret_line())
	var col := edit.get_caret_column()
	var left := RegEx.create_from_string("[A-Za-z0-9_]*$").search(line.substr(0, col))
	var right := RegEx.create_from_string("^[A-Za-z0-9_]*").search(line.substr(col))
	return (left.get_string() if left else "") + (right.get_string() if right else "")


func _after_dot() -> bool:
	var line := edit.get_line(edit.get_caret_line()).substr(0, edit.get_caret_column())
	var before := line.substr(0, line.length() - _word_before_caret().length())
	return before.ends_with(".")


# Hovering a red line shows its mistake.
func _on_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and key.keycode == KEY_F1:
		ScriptHelp.open(self, host, _word_at_caret())
		edit.accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion == null:
		return
	var at := edit.get_line_column_at_pos(Vector2i(motion.position), false)
	edit.tooltip_text = _line_messages.get(at.y, tooltip_text) if at.y >= 0 else tooltip_text

class_name DebugLogTab
extends VBoxContainer
## The debug menu's Log tab: the log history, filtered by level and category, newest last.

var _levels: Dictionary[LogEntry.Level, CheckBox] = {}
var _category := LineEdit.new()
var _text := RichTextLabel.new()
var _dirty := true


func _init() -> void:
	name = "Log"
	var row := HBoxContainer.new()
	add_child(row)
	for level: LogEntry.Level in LogEntry.Level.values():
		var check := CheckBox.new()
		check.text = LogEntry.Level.keys()[level]
		check.button_pressed = level != LogEntry.Level.TRACE
		check.toggled.connect(_refresh.unbind(1))
		row.add_child(check)
		_levels[level] = check
	_category.placeholder_text = "Category"
	_category.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_category.text_changed.connect(_refresh.unbind(1))
	row.add_child(_category)
	var clear := Button.new()
	clear.text = "Clear"
	clear.pressed.connect(
		func() -> void:
			Log.clear_history()
			_refresh()
	)
	row.add_child(clear)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.scroll_following = true
	_text.selection_enabled = true
	add_child(_text)


func _ready() -> void:
	Log.entry_logged.connect(func(_e: LogEntry) -> void: _dirty = true)
	visibility_changed.connect(_refresh)


func _process(_delta: float) -> void:
	if _dirty and is_visible_in_tree():
		_refresh()


## The lines of [param entries] whose level is in [param levels] and whose category contains
## [param category] (any case).
static func lines(
	entries: Array[LogEntry], levels: Array[LogEntry.Level], category: String
) -> PackedStringArray:
	var out := PackedStringArray()
	for e in entries:
		if e.level in levels and (category == "" or e.category.containsn(category)):
			out.append(e.format())
	return out


func _refresh() -> void:
	_dirty = false
	if not is_visible_in_tree():
		return
	var levels: Array[LogEntry.Level] = []
	for level in _levels:
		if _levels[level].button_pressed:
			levels.append(level)
	_text.text = "\n".join(lines(Log.get_history(), levels, _category.text.strip_edges()))

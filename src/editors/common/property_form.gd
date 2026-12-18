class_name PropertyForm
extends GridContainer
## A form for some exported properties of a resource: each gets the control its type and export
## hint call for (check box, number with its range, enum list, text, multi-line text or script,
## picture or file, position, colour, list of words), under its name from [FieldTexts] with
## that help on hover. [method apply] writes the values back.

## A field was changed by the user.
signal changed(prop: String)

## Width of the label column, so forms stacked in one panel line up.
const LABEL_WIDTH := 220

## Sets up each script field: func(field: ScriptField, prop: String, text: String) calling
## [method ScriptField.setup] with the scripts' host and checker.
var script_setup := Callable()
## Hover text per property, over the help in [FieldTexts].
var tooltips: Dictionary[String, String] = {}
## Words a text property may take, picked from a list (e.g. weapon ids); set before building.
var choices: Dictionary[String, PackedStringArray] = {}
## What an empty word in [member choices] shows as, per property (default "Automatic").
var blank_words: Dictionary[String, String] = {}
## Array-of-resource properties edited as lists: prop -> [make: Callable, title_of: Callable,
## props: Array[String]], as for [method ResourceListField.setup]; set before building.
var lists: Dictionary[String, Array] = {}
var _read: Dictionary[String, Callable] = {}


func _init() -> void:
	columns = 2
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Show [param props] of [param target]; [param scripts] are edited as code.
func build(target: Object, props: Array[String], scripts: Array[String] = []) -> void:
	for c in get_children():
		c.queue_free()
	_read.clear()
	var infos: Dictionary[String, Dictionary] = {}
	for p: Dictionary in target.get_property_list():
		infos[p["name"]] = p
	for prop in props:
		if not infos.has(prop):
			push_error("PropertyForm: no property '%s'" % prop)
			continue
		var label := Label.new()
		label.text = FieldTexts.label(target, prop)
		label.theme_type_variation = &"DimLabel"
		label.custom_minimum_size.x = LABEL_WIDTH
		label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		add_child(label)
		var field := _field(infos[prop], target.get(prop), prop in scripts)
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(field)
		var help: String = tooltips.get(prop, FieldTexts.help(target, prop))
		if help != "":
			label.mouse_filter = Control.MOUSE_FILTER_PASS
			label.tooltip_text = help
			field.tooltip_text = help
			for c: Node in field.get_children():
				if c is Control:
					(c as Control).tooltip_text = help


## Add a row of [param field] named [param title], with [param help] on hover, for a field no
## property gives: after the properties, or first when [param first]. Call after [method build].
func add_field(title: String, help: String, field: Control, first := false) -> void:
	var label := Label.new()
	label.text = title
	label.theme_type_variation = &"DimLabel"
	label.custom_minimum_size.x = LABEL_WIDTH
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.tooltip_text = help
	add_child(label)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.tooltip_text = help
	add_child(field)
	if first:
		move_child(label, 0)
		move_child(field, 1)


## The value the form shows for [param prop].
func value(prop: String) -> Variant:
	return _read[prop].call()


## Write the form's values onto [param to].
func apply(to: Object) -> void:
	for prop in _read:
		to.set(prop, _read[prop].call())


func _field(info: Dictionary, current: Variant, is_script: bool) -> Control:
	var prop: String = info["name"]
	var type: int = info["type"]
	var hint: int = info["hint"]
	var hint_string: String = info["hint_string"]
	match type:
		TYPE_BOOL:
			var check := CheckBox.new()
			check.button_pressed = current
			_notify(check.toggled, prop)
			_read[prop] = func() -> bool: return check.button_pressed
			return check
		TYPE_INT when hint == PROPERTY_HINT_ENUM:
			return _enum(prop, hint_string, current)
		TYPE_STRING when hint == PROPERTY_HINT_ENUM:
			return _choice(prop, hint_string.split(","), str(current))
		TYPE_STRING when choices.has(prop):
			return _choice(prop, choices[prop], str(current))
		TYPE_INT, TYPE_FLOAT:
			var spin := _spin(hint_string if hint == PROPERTY_HINT_RANGE else "", type == TYPE_INT)
			spin.value = current
			_notify(spin.value_changed, prop)
			if type == TYPE_INT:
				_read[prop] = func() -> int: return int(spin.value)
			else:
				_read[prop] = func() -> float: return spin.value
			return spin
		TYPE_VECTOR2:
			var v: Vector2 = current
			var box := HBoxContainer.new()
			var x := _spin("", false)
			var y := _spin("", false)
			x.prefix = "x"
			y.prefix = "y"
			x.value = v.x
			y.value = v.y
			box.add_child(x)
			box.add_child(y)
			_notify(x.value_changed, prop)
			_notify(y.value_changed, prop)
			_read[prop] = func() -> Vector2: return Vector2(x.value, y.value)
			return box
		TYPE_COLOR:
			var pick := ColorPickerButton.new()
			pick.color = current
			_notify(pick.color_changed, prop)
			_read[prop] = func() -> Color: return pick.color
			return pick
		TYPE_ARRAY when lists.has(prop):
			return _resources(prop, current)
		TYPE_ARRAY:
			return _list(prop, hint_string, current)
		TYPE_DICTIONARY:
			return _pairs(prop, current)
	var text: String = str(current)
	if is_script or hint == PROPERTY_HINT_MULTILINE_TEXT:
		if is_script:
			return _script(prop, text)
		var edit := TextEdit.new()
		edit.text = text
		edit.custom_minimum_size = Vector2(420, 90)
		edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		_notify(edit.focus_exited, prop)
		_read[prop] = func() -> String: return edit.text
		return edit
	var line := LineEdit.new()
	line.text = text
	line.custom_minimum_size.x = 280
	_read[prop] = func() -> String: return line.text.strip_edges()
	_notify(line.text_submitted, prop)
	_notify(line.focus_exited, prop)
	if hint == PROPERTY_HINT_FILE:
		return _file(line, hint_string)
	return line


## Dictionaries of words to numbers, written "fuel=10, ammo=2.5".
func _pairs(prop: String, value: Variant) -> LineEdit:
	var current: Dictionary = value
	var line := LineEdit.new()
	var parts := PackedStringArray()
	for k: Variant in current:
		parts.append("%s=%s" % [k, current[k]])
	line.text = ", ".join(parts)
	_notify(line.text_submitted, prop)
	_notify(line.focus_exited, prop)
	_read[prop] = func() -> Dictionary:
		var out: Dictionary = current.duplicate()
		out.clear()
		for part in line.text.split(",", false):
			var kv := part.split("=")
			if kv.size() == 2 and kv[0].strip_edges() != "":
				out[kv[0].strip_edges()] = float(kv[1])
		return out
	return line


func _notify(sig: Signal, prop: String) -> void:
	sig.connect(func(_a: Variant = null) -> void: changed.emit(prop))


func _enum(prop: String, hint_string: String, current: Variant) -> OptionButton:
	var option := OptionButton.new()
	var n := 0
	for part in hint_string.split(","):
		var pair := part.split(":")
		var v := int(pair[1]) if pair.size() > 1 else n
		option.add_item(pair[0].capitalize(), v)
		n = v + 1
	var at: int = current
	option.select(option.get_item_index(at))
	_notify(option.item_selected, prop)
	_read[prop] = func() -> int: return option.get_selected_id()
	return option


# One of [param words]; an empty word shows as "Automatic".
func _choice(prop: String, words: PackedStringArray, current: String) -> OptionButton:
	var option := OptionButton.new()
	var blank: String = blank_words.get(prop, "Automatic")
	for w in words:
		option.add_item(w if w != "" else blank)
		option.set_item_metadata(option.item_count - 1, w)
	option.select(maxi(words.find(current), 0))
	_notify(option.item_selected, prop)
	_read[prop] = func() -> String:
		return str(option.get_selected_metadata()) if option.selected >= 0 else ""
	return option


func _resources(prop: String, current: Variant) -> ResourceListField:
	var spec: Array = lists[prop]
	var listed: Array = spec[2]
	var props: Array[String] = []
	props.assign(listed)
	var make: Callable = spec[0]
	var title_of: Callable = spec[1]
	var items: Array = current
	var field := ResourceListField.new()
	field.choices = choices
	field.blank_words = blank_words
	field.lists = lists
	field.setup(self, items, make, title_of, props)
	_notify(field.changed, prop)
	var typed: Array = (current as Array).duplicate()  # keeps the property's element type
	_read[prop] = func() -> Array:
		var out := typed.duplicate()
		out.clear()
		out.append_array(field.items)
		return out
	return field


static func _spin(range_hint: String, whole: bool) -> SpinBox:
	var spin := SpinBox.new()
	var parts := range_hint.split(",")
	spin.min_value = float(parts[0]) if parts.size() > 1 else -1e9
	spin.max_value = float(parts[1]) if parts.size() > 1 else 1e9
	spin.step = float(parts[2]) if parts.size() > 2 else (1.0 if whole else 0.01)
	spin.custom_minimum_size.x = 120
	return spin


## Arrays of words or whole numbers, written comma-separated.
func _list(prop: String, hint_string: String, value: Variant) -> LineEdit:
	var current: Array = value
	var line := LineEdit.new()
	line.text = ", ".join(current.map(func(v: Variant) -> String: return str(v)))
	_notify(line.text_submitted, prop)
	_notify(line.focus_exited, prop)
	var ints := hint_string.begins_with("%d" % TYPE_INT)
	_read[prop] = func() -> Array:
		var words: Array = []
		for w in line.text.split(",", false):
			if w.strip_edges() != "":
				words.append(int(w) if ints else w.strip_edges())
		var out: Array = current.duplicate()
		out.assign(words)
		return out
	return line


# A file: its picture (or name) with Choose and Clear; [param line] holds the path, unseen.
func _file(line: LineEdit, filters: String) -> HBoxContainer:
	var box := HBoxContainer.new()
	line.visible = false
	box.add_child(line)
	var picture := filters.contains("png") or filters.contains("jpg")
	var thumb := TextureRect.new()
	thumb.custom_minimum_size = Vector2(96, 54)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.visible = picture
	box.add_child(thumb)
	var shown := Label.new()
	shown.theme_type_variation = &"DimLabel"
	shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shown.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(shown)
	var show := func(path: String) -> void:
		shown.text = path.get_file() if path != "" else "(none)"
		shown.tooltip_text = path
		thumb.texture = Paths.texture(path) if picture else null
	show.call(line.text)
	line.text_submitted.connect(show)
	var browse := Button.new()
	browse.text = "Choose..."
	EditorIcons.decorate(browse)
	browse.pressed.connect(
		func() -> void:
			var dialog := FileDialog.new()
			dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
			dialog.access = FileDialog.ACCESS_RESOURCES
			if filters:
				dialog.filters = filters.split(",")
			dialog.file_selected.connect(
				func(p: String) -> void:
					line.text = p
					line.text_submitted.emit(p)
			)
			dialog.file_selected.connect(dialog.queue_free.unbind(1))
			dialog.canceled.connect(dialog.queue_free)
			add_child(dialog)
			dialog.popup_centered_ratio(0.6)
	)
	var clear := Button.new()
	clear.text = "Clear"
	EditorIcons.decorate(clear)
	clear.pressed.connect(
		func() -> void:
			line.clear()
			line.text_submitted.emit("")
	)
	box.add_child(browse)
	box.add_child(clear)
	return box


func _script(prop: String, text: String) -> ScriptField:
	var field := ScriptField.new()
	if script_setup.is_valid():
		script_setup.call(field, prop, text)
	else:
		field.setup(text, MissionHost.new(), Callable())
	_notify(field.edit.focus_exited, prop)
	_read[prop] = func() -> String: return field.text()
	return field

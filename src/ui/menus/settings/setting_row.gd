class_name SettingRow
extends PanelContainer
## One row of the settings screen, built from a setting's definition ([method SettingsFile.def]):
## its label on the left, a control for its type on the right. [method load_from] and
## [method store_to] read and write it in a settings file; [member value] is what the control
## shows. Volume rows preview as they move; key rows rebind the input map directly.

## The player changed the value.
signal changed(row: SettingRow)
## The mouse or focus came to the row.
signal hovered(row: SettingRow)

## Width of the control column.
const CONTROL_W := 460.0

## The setting's definition.
var def: Dictionary = {}
## The control's value (bus rows: [code][volume, mute][/code]; key and test rows: null).
var value: Variant:
	get = _get_value,
	set = _set_value
## The microphone test, on the [code]mic_test[/code] row.
var test: MicTest

var _type := ""
var _option: OptionButton
var _toggle: CheckBox
var _slider: HSlider
var _readout: Label
var _mute: CheckBox
var _rebind: ActionRebindButton
var _values: Array = []
var _quiet := false
var _plain := StyleBoxFlat.new()
var _lit := StyleBoxFlat.new()


## Build the row for [param setting].
func setup(setting: Dictionary) -> void:
	def = setting
	_type = def["type"]
	_plain.bg_color = Color(0, 0, 0, 0)
	_lit.bg_color = Color(0.8, 0.92, 1.0, 0.06)
	_lit.border_width_left = 2
	_lit.border_color = Color(0.8, 0.92, 1.0, 0.8)
	for box: StyleBoxFlat in [_plain, _lit]:
		box.content_margin_left = 12
		box.content_margin_right = 12
		box.content_margin_top = 6
		box.content_margin_bottom = 6
	lit(false)
	mouse_entered.connect(func() -> void: hovered.emit(self))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	add_child(row)
	var label := Label.new()
	label.text = str(def["label"]).to_upper()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var holder := HBoxContainer.new()
	holder.custom_minimum_size.x = CONTROL_W
	holder.add_theme_constant_override(&"separation", 10)
	row.add_child(holder)
	_build_control(holder)
	for c in _controls():
		c.focus_entered.connect(func() -> void: hovered.emit(self))
		c.mouse_entered.connect(func() -> void: hovered.emit(self))


## Highlight the row ([param on]) while the details panel explains it.
func lit(on: bool) -> void:
	add_theme_stylebox_override(&"panel", _lit if on else _plain)


## Show the value stored in [param cfg] (or the default).
func load_from(cfg: ConfigFile) -> void:
	match _type:
		"bus":
			var bus := _bus()
			value = [
				cfg.get_value("audio", "%s_vol" % bus, 1.0),
				cfg.get_value("audio", "%s_mute" % bus, false)
			]
		"binding":
			_rebind.refresh()
		"mic_test":
			pass
		_:
			value = SettingsFile.value(cfg, _id())


## Write the value into [param cfg].
func store_to(cfg: ConfigFile) -> void:
	match _type:
		"bus":
			var v: Array = value
			cfg.set_value("audio", "%s_vol" % _bus(), v[0])
			cfg.set_value("audio", "%s_mute" % _bus(), v[1])
		"binding", "mic_test":
			pass
		_:
			SettingsFile.store(cfg, _id(), value)


## Show the setting's default.
func reset() -> void:
	if _type == "bus":
		value = [1.0, false]
	elif _type == "binding":
		_rebind.refresh()
	elif _type != "mic_test":
		value = def.get("default")


## The default, as the details panel shows it.
func default_text() -> String:
	var d: Variant = def.get("default")
	match _type:
		"toggle":
			return "On" if d else "Off"
		"choice":
			var options: Array = def["options"]
			var i: int = _values.find(d)
			return str(options[i]) if i in range(options.size()) else ""
		"slider":
			var n: float = d
			return "%d%s" % [roundi(n), def.get("unit", "")]
		"bus":
			return "100%"
		"monitor":
			return "Current"
		"resolution":
			return str(d)
	return ""


func _build_control(holder: HBoxContainer) -> void:
	match _type:
		"toggle":
			_toggle = CheckBox.new()
			_toggle.toggled.connect(_on_changed)
			holder.add_child(_toggle)
		"slider", "bus":
			_slider = HSlider.new()
			_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_slider.min_value = def.get("min", 0.0)
			_slider.max_value = def.get("max", 1.0)
			_slider.step = def.get("step", 0.01)
			_slider.value_changed.connect(_on_changed)
			_readout = Label.new()
			_readout.custom_minimum_size.x = 56
			_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			holder.add_child(_slider)
			holder.add_child(_readout)
			if _type == "bus":
				_mute = CheckBox.new()
				_mute.text = "MUTE"
				_mute.toggled.connect(_on_changed)
				holder.add_child(_mute)
		"binding":
			_rebind = ActionRebindButton.new()
			_rebind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_rebind.action = StringName(str(def["id"]).get_slice("/", 1))
			_rebind.pressed.connect(func() -> void: changed.emit(self))
			holder.add_child(_rebind)
		"mic_test":
			test = MicTest.new()
			test.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			holder.add_child(test)
		_:
			_option = OptionButton.new()
			_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_option.fit_to_longest_item = false
			_option.clip_text = true
			_option.custom_minimum_size.x = 120
			_fill_options()
			_option.item_selected.connect(_on_changed)
			holder.add_child(_option)


func _fill_options() -> void:
	_values = []
	var labels: Array[String] = []
	match _type:
		"choice":
			for o: Variant in def["options"]:
				labels.append(str(o))
			_values = def.get("values", range(labels.size()))
		"monitor":
			labels.append("Current")
			_values.append(-1)
			for i in DisplayServer.get_screen_count():
				var size := DisplayServer.screen_get_size(i)
				labels.append("Monitor %d  (%dx%d)" % [i + 1, size.x, size.y])
				_values.append(i)
		"resolution":
			var screen := DisplayServer.window_get_current_screen()
			for r in DisplayService.resolutions(screen):
				labels.append("%dx%d" % [r.x, r.y])
				_values.append("%dx%d" % [r.x, r.y])
			if not labels.is_empty():
				labels[0] += "  (native)"
		"output_device":
			for d in AudioServer.get_output_device_list():
				labels.append(d)
				_values.append(d)
		"input_device":
			for d in AudioServer.get_input_device_list():
				labels.append(d)
				_values.append(d)
	for l in labels:
		_option.add_item(l)


func _controls() -> Array[Control]:
	var out: Array[Control] = []
	for c: Control in [_option, _toggle, _slider, _mute, _rebind]:
		if c != null:
			out.append(c)
	return out


func _id() -> String:
	return def["id"]


func _bus() -> String:
	return str(def["id"]).get_slice("/", 1)


func _get_value() -> Variant:
	match _type:
		"toggle":
			return _toggle.button_pressed
		"slider":
			return _slider.value
		"bus":
			return [_slider.value, _mute.button_pressed]
		"binding", "mic_test":
			return null
	var i := _option.selected
	return _values[i] if i in range(_values.size()) else def.get("default")


func _set_value(v: Variant) -> void:
	_quiet = true
	match _type:
		"toggle":
			_toggle.button_pressed = v
		"slider":
			_slider.value = v
		"bus":
			var pair: Array = v
			_slider.value = pair[0]
			_mute.button_pressed = pair[1]
		"binding", "mic_test":
			pass
		_:
			var i := _values.find(v)
			if i == -1 and _type == "resolution" and str(v) != "":  # a size not in the list
				_option.add_item(str(v))
				_values.append(v)
				i = _values.size() - 1
			_option.select(maxi(i, 0) if not _values.is_empty() else -1)
	_quiet = false
	_update_readout()


func _on_changed(_v: Variant = null) -> void:
	_update_readout()
	if _type == "bus":
		AudioService.set_bus(StringName(_bus()), _slider.value, _mute.button_pressed)
	elif _type == "input_device" and value is String and value != "":
		AudioServer.input_device = value  # the microphone test hears the chosen one
	if not _quiet:
		changed.emit(self)


func _update_readout() -> void:
	if _toggle:
		_toggle.text = "ON" if _toggle.button_pressed else "OFF"
	if _readout == null:
		return
	if _type == "bus":
		_readout.text = "%d%%" % roundi(_slider.value * 100.0)
	else:
		_readout.text = "%d%s" % [roundi(_slider.value), def.get("unit", "")]

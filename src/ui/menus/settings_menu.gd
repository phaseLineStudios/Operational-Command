class_name SettingsMenu
extends Control
## Video, audio and control settings. Volumes are heard as they move; Apply saves everything,
## Back without Apply puts the saved settings back. Opened as a screen it returns to the main
## menu; inside another screen (the pause menu) it emits [signal back_requested].

## Back was pressed.
signal back_requested

## What the Controls tab calls each rebindable action.
const ACTION_LABELS: Dictionary[StringName, String] = {
	&"ptt": "Push to Talk",
	&"radio_type": "Type an Order",
	&"pause_menu": "Pause Menu",
}

var _cfg := SettingsFile.open()
var _volumes: Dictionary[StringName, HSlider] = {}
var _mutes: Dictionary[StringName, CheckBox] = {}
var _rebinds: Array[ActionRebindButton] = []

@onready var _mode: OptionButton = %Mode
@onready var _res: OptionButton = %Resolution
@onready var _vsync: CheckBox = %VSync
@onready var _crt: CheckBox = %CrtEffect
@onready var _scale: HSlider = %RenderScale
@onready var _scale_label: Label = %ScaleValue
@onready var _fps: SpinBox = %FPSCap
@onready var _output: OptionButton = %OutputDevice
@onready var _input: OptionButton = %InputDevice


func _ready() -> void:
	_mode.add_item("Windowed")
	_mode.add_item("Fullscreen")
	for r in DisplayService.RESOLUTIONS:
		_res.add_item("%dx%d" % [r.x, r.y])
	for d in AudioServer.get_output_device_list():
		_output.add_item(d)
	for d in AudioServer.get_input_device_list():
		_input.add_item(d)
	_build_buses()
	_build_rebinds()
	_scale.value_changed.connect(func(v: float) -> void: _scale_label.text = "%d%%" % v)
	(%Back as Button).pressed.connect(_back)
	(%Apply as Button).pressed.connect(apply)
	(%Defaults as Button).pressed.connect(_defaults)
	(%ResetBindings as Button).pressed.connect(_reset_bindings)
	_show(_cfg)


## Save the settings on screen and put them into effect.
func apply() -> void:
	_cfg.set_value("video", "mode", _mode.selected)
	_cfg.set_value("video", "res_index", _res.selected)
	_cfg.set_value("video", "vsync", _vsync.button_pressed)
	_cfg.set_value("video", "scale_pct", _scale.value)
	_cfg.set_value("video", "fps_cap", _fps.value)
	_cfg.set_value("video", CrtLayer.SETTING, _crt.button_pressed)
	for bus in _volumes:
		_cfg.set_value("audio", "%s_vol" % bus, _volumes[bus].value)
		_cfg.set_value("audio", "%s_mute" % bus, _mutes[bus].button_pressed)
	if _output.selected >= 0:
		_cfg.set_value("audio", "output_device", _output.get_item_text(_output.selected))
	if _input.selected >= 0:
		_cfg.set_value("audio", "input_device", _input.get_item_text(_input.selected))
	SettingsFile.store_bindings(_cfg)
	_cfg.save(SettingsFile.PATH)
	Display.apply_window(_cfg)
	Display.apply()
	Crt.enabled = _crt.button_pressed
	Audio.apply(_cfg)


func _show(cfg: ConfigFile) -> void:
	var mode: int = cfg.get_value("video", "mode", 0)
	var res: int = cfg.get_value("video", "res_index", 0)
	_mode.select(mode)
	_res.select(res)
	_vsync.button_pressed = cfg.get_value("video", "vsync", true)
	_scale.value = cfg.get_value("video", "scale_pct", 100.0)
	_fps.value = cfg.get_value("video", "fps_cap", 0.0)
	_crt.button_pressed = cfg.get_value("video", CrtLayer.SETTING, true)
	for bus in _volumes:
		_volumes[bus].value = cfg.get_value("audio", "%s_vol" % bus, 1.0)
		_mutes[bus].button_pressed = cfg.get_value("audio", "%s_mute" % bus, false)
	var output: String = cfg.get_value("audio", "output_device", AudioServer.output_device)
	var input: String = cfg.get_value("audio", "input_device", AudioServer.input_device)
	_select(_output, output)
	_select(_input, input)


static func _select(options: OptionButton, text: String) -> void:
	for i in options.item_count:
		if options.get_item_text(i) == text:
			options.select(i)


func _build_buses() -> void:
	var grid: GridContainer = %BusesList
	for bus in AudioService.BUSES:
		if AudioServer.get_bus_index(bus) == -1:
			continue
		var name_label := Label.new()
		name_label.text = bus
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.01
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value := Label.new()
		var mute := CheckBox.new()
		mute.text = "Mute"
		for c: Control in [name_label, slider, value, mute]:
			grid.add_child(c)
		_volumes[bus] = slider
		_mutes[bus] = mute
		var preview := func(_v: Variant) -> void:
			value.text = "%d%%" % roundi(slider.value * 100.0)
			AudioService.set_bus(bus, slider.value, mute.button_pressed)
		slider.value_changed.connect(preview)
		mute.toggled.connect(preview)


func _build_rebinds() -> void:
	var template: ActionRebindButton = $RebindTemplate
	for action in SettingsFile.REBINDABLE:
		if not InputMap.has_action(action):
			continue
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = ACTION_LABELS.get(action, String(action).capitalize())
		label.custom_minimum_size.x = 200
		var button := template.duplicate() as ActionRebindButton
		button.visible = true
		button.action = action
		row.add_child(label)
		row.add_child(button)
		(%ControlsList as Control).add_child(row)
		_rebinds.append(button)


func _defaults() -> void:
	_cfg = ConfigFile.new()
	InputMap.load_from_project_settings()
	_show(_cfg)
	for b in _rebinds:
		b.refresh()
	apply()


func _reset_bindings() -> void:
	SettingsFile.reset_bindings(_cfg)
	for b in _rebinds:
		b.refresh()


func _back() -> void:
	_cfg = SettingsFile.open()
	InputMap.load_from_project_settings()
	SettingsFile.apply_bindings(_cfg)
	Audio.apply(_cfg)
	_show(_cfg)
	if get_tree().current_scene == self:
		Session.goto(Session.Screen.MAIN_MENU)
	back_requested.emit()

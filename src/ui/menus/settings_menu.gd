class_name SettingsMenu
extends Control
## The settings screen: categories on the left, the category's settings as rows in the middle
## (one [SettingRow] per [method SettingsFile.defs] entry), and on the right what the setting
## under the mouse does and its default. Volumes are heard as they move and keys rebind at once;
## the rest takes effect on Apply, which saves and calls [code]apply_settings[/code] on
## [constant SettingsFile.GROUP]. A changed display setting asks to be kept and reverts after
## [constant KEEP_S] seconds. Back with unsaved changes asks first, then puts the saved settings
## back. Opened as a screen it returns to the main menu; inside another screen (the pause menu)
## it emits [signal back_requested].

## Back was pressed (and nothing unsaved is left).
signal back_requested

## Seconds to keep a display change before it reverts by itself.
const KEEP_S := 15

## The settings file (tests use their own).
var path := SettingsFile.PATH

var _cfg: ConfigFile
var _rows: Array[SettingRow] = []
var _pages: Dictionary[String, Control] = {}
var _tabs: Dictionary[String, Button] = {}
var _dirty := false
var _presetting := false
var _mic: MicTest
## The settings before a display change, to go back to.
var _undo: ConfigFile
var _keep_left := 0
var _keep_timer := Timer.new()
## What OK in the confirmation does: "keep" (display) or "discard" (leave unsaved).
var _asking := ""

@onready var _title: Label = $OCMenuContainer/Root/TopBar/Row/Title
@onready var _confirm: OCMenuConfirmation = %Confirm


func _ready() -> void:
	_cfg = SettingsFile.open(path)
	_build()
	(%Back as Button).pressed.connect(_back)
	(%Apply as Button).pressed.connect(apply)
	(%Defaults as Button).pressed.connect(_defaults)
	_keep_timer.timeout.connect(_tick_keep)
	add_child(_keep_timer)
	_confirm.ok_pressed.connect(_on_confirm.bind(true))
	_confirm.cancel_pressed.connect(_on_confirm.bind(false))
	_confirm.close_pressed.connect(_on_confirm.bind(false))
	_load_rows(_cfg)
	show_category(SettingsFile.categories()[0])


## Show the settings of [param category].
func show_category(category: String) -> void:
	for c in _pages:
		_pages[c].visible = c == category
		_tabs[c].set_pressed_no_signal(c == category)
	for r in _rows:
		if r.def["category"] == category:
			_explain(r)
			return


## There are changes on screen that are not applied.
func is_dirty() -> bool:
	return _dirty


## The row of setting [param id], or null.
func row(id: String) -> SettingRow:
	for r in _rows:
		if r.def["id"] == id:
			return r
	return null


## Save the settings on screen and put them into effect.
func apply() -> void:
	var before := SettingsFile.open(path)
	for r in _rows:
		r.store_to(_cfg)
	SettingsFile.store_bindings(_cfg)
	_cfg.save(path)
	get_tree().call_group(SettingsFile.GROUP, &"apply_settings", _cfg)
	_set_dirty(false)
	if _display_changed(before, _cfg):
		_ask_keep(before)


static func _display_changed(a: ConfigFile, b: ConfigFile) -> bool:
	for d in SettingsFile.defs():
		var id: String = d["id"]
		if d.get("confirm", false) and SettingsFile.value(a, id) != SettingsFile.value(b, id):
			return true
	return false


func _build() -> void:
	var sidebar: VBoxContainer = %Sidebar
	var pages: VBoxContainer = %Pages
	var group := ButtonGroup.new()
	for c in SettingsFile.categories():
		var tab := Button.new()
		tab.text = c
		tab.toggle_mode = true
		tab.button_group = group
		tab.theme_type_variation = &"MenuItem"
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.pressed.connect(show_category.bind(c))
		sidebar.add_child(tab)
		_tabs[c] = tab
		var page := VBoxContainer.new()
		page.add_theme_constant_override(&"separation", 2)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var header := Label.new()
		header.text = "// " + c
		header.theme_type_variation = &"HeaderLabel"
		header.custom_minimum_size.y = 36
		page.add_child(header)
		pages.add_child(page)
		_pages[c] = page
	for d in SettingsFile.defs():
		var r := SettingRow.new()
		r.setup(d)
		_pages[str(d["category"])].add_child(r)
		r.changed.connect(_on_row_changed)
		r.hovered.connect(_explain)
		_rows.append(r)
		if r.test:
			_mic = r.test


func _load_rows(cfg: ConfigFile) -> void:
	for r in _rows:
		r.load_from(cfg)
	var gate := row("audio/mic_gate")
	if _mic and gate:
		_mic.gate_pct = gate.value


func _on_row_changed(r: SettingRow) -> void:
	_set_dirty(true)
	if _presetting:
		return
	var id: String = r.def["id"]
	var quality := row("video/quality")
	if id == "video/quality":
		var q: int = r.value
		if q < 3:  # a preset: set what it covers
			_presetting = true
			for other in _rows:
				if other.def.has("preset"):
					var preset: Array = other.def["preset"]
					other.value = preset[q]
			_presetting = false
	elif r.def.has("preset") and quality:
		var q: int = quality.value
		var preset: Array = r.def["preset"]
		if q < 3 and r.value != preset[q]:
			quality.value = 3  # Custom
	elif id == "audio/mic_gate" and _mic:
		_mic.gate_pct = r.value


func _explain(r: SettingRow) -> void:
	for other in _rows:
		other.lit(other == r)
	(%DetailTitle as Label).text = "// " + str(r.def["label"]).to_upper()
	(%DetailText as Label).text = str(r.def.get("help", ""))
	var d := r.default_text()
	(%DetailDefault as Label).text = "DEFAULT: " + d.to_upper() if not d.is_empty() else ""


func _set_dirty(on: bool) -> void:
	_dirty = on
	_title.text = "SETTINGS  //  UNSAVED CHANGES" if on else "SETTINGS"


func _defaults() -> void:
	SettingsFile.reset_bindings(_cfg)
	var shown := ConfigFile.new()
	for r in _rows:
		r.reset()
		r.store_to(shown)
	Audio.apply_settings(shown)  # volumes are heard at once, as when dragged
	_set_dirty(true)


func _ask_keep(before: ConfigFile) -> void:
	_undo = before
	_keep_left = KEEP_S
	_asking = "keep"
	_confirm.window_title = "Display Settings"
	(_confirm.get_node("%OkButton") as Button).text = "KEEP"
	(_confirm.get_node("%CancelButton") as Button).text = "REVERT"
	_keep_text()
	_confirm.popup_centered()
	_keep_timer.start(1.0)


func _keep_text() -> void:
	_confirm.description = ("Keep these display settings?\nReverting in %d seconds." % _keep_left)


func _tick_keep() -> void:
	_keep_left -= 1
	if _keep_left <= 0:
		_on_confirm(false)
	else:
		_keep_text()


func _on_confirm(ok: bool) -> void:
	_keep_timer.stop()
	_confirm.hide()
	var asked := _asking
	_asking = ""
	if asked == "keep" and not ok:
		_cfg = _undo
		_cfg.save(path)
		get_tree().call_group(SettingsFile.GROUP, &"apply_settings", _cfg)
		_load_rows(_cfg)
	elif asked == "discard" and ok:
		_leave()


func _back() -> void:
	if not _dirty:
		_leave()
		return
	_asking = "discard"
	_confirm.window_title = "Unsaved Changes"
	(_confirm.get_node("%OkButton") as Button).text = "DISCARD"
	(_confirm.get_node("%CancelButton") as Button).text = "STAY"
	_confirm.description = "Leave without applying? The changes will be lost."
	_confirm.popup_centered()


# put the saved settings back (volumes and keys changed live), then go
func _leave() -> void:
	_cfg = SettingsFile.open(path)
	InputMap.load_from_project_settings()
	SettingsFile.apply_bindings(_cfg)
	Audio.apply_settings(_cfg)
	_load_rows(_cfg)
	_set_dirty(false)
	if get_tree().current_scene == self:
		Session.goto(Session.Screen.MAIN_MENU)
	back_requested.emit()

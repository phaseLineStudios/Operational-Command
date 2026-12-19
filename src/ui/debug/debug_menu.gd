class_name DebugMenu
extends Window
## The debug menu ([code]open_debug_menu[/code], F3): Log, General (metrics display, scene
## loader, saving speech transmissions), Scene (debug switches of the running scene), Save
## Editor and Mission tabs.

## Folders the scene loader does not list.
const SKIP_DIRS: Array[String] = ["addons", ".godot", "tests"]

var _metrics: MetricsDisplay
var _scenes := OptionButton.new()
var _scene_options := DebugSceneOptions.new()
var _save_editor := DebugSaveEditor.new()
var _mission := DebugMissionTab.new()


func _init(metrics: MetricsDisplay) -> void:
	_metrics = metrics
	title = "Debug"
	visible = false
	wrap_controls = false
	close_requested.connect(hide)
	var tabs := TabContainer.new()
	tabs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	add_child(tabs)
	tabs.add_child(DebugLogTab.new())
	tabs.add_child(_general())
	for tab: Control in [_scene_options, _save_editor, _mission]:
		tabs.add_child(tab)


## Show the menu with the running scene's current state.
func open() -> void:
	popup_centered_ratio(0.5)
	_scene_options.scan()
	_save_editor.refresh()
	_mission.refresh()


## Every scene file of the project under [param dir], sorted, without [constant SKIP_DIRS].
static func scene_paths(dir := "res://") -> PackedStringArray:
	var out := PackedStringArray()
	for entry in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			if not entry.trim_suffix("/") in SKIP_DIRS:
				out.append_array(scene_paths(dir.path_join(entry.trim_suffix("/"))))
		elif entry.get_extension() in ["tscn", "scn"]:
			out.append(dir.path_join(entry))
	out.sort()
	return out


func _general() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "General"
	var metrics_row := HBoxContainer.new()
	var metrics_label := Label.new()
	metrics_label.text = "Metrics"
	metrics_row.add_child(metrics_label)
	var style := OptionButton.new()
	for key: String in MetricsDisplay.Style.keys():
		style.add_item(key.capitalize())
	style.select(_metrics.style)
	style.item_selected.connect(func(i: int) -> void: _metrics.style = i as MetricsDisplay.Style)
	metrics_row.add_child(style)
	box.add_child(metrics_row)
	var scene_row := HBoxContainer.new()
	_scenes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for path in scene_paths():
		_scenes.add_item(path.trim_prefix("res://").get_basename())
		_scenes.set_item_metadata(_scenes.item_count - 1, path)
	scene_row.add_child(_scenes)
	var load_button := Button.new()
	load_button.text = "Load Scene"
	load_button.pressed.connect(_load_scene)
	scene_row.add_child(load_button)
	box.add_child(scene_row)
	var record := CheckButton.new()
	record.text = "Save speech transmissions (%s)" % SpeechToText.RECORD_DIR
	record.button_pressed = SpeechToText.save_transmissions
	record.toggled.connect(func(on: bool) -> void: SpeechToText.save_transmissions = on)
	box.add_child(record)
	return box


func _load_scene() -> void:
	if _scenes.selected < 0:
		return
	var path: String = _scenes.get_item_metadata(_scenes.selected)
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	hide()

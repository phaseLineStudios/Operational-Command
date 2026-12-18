class_name TerrainTool
extends RefCounted
## One tool of the [TerrainEditor]: its options, what it does with the mouse and keys on the
## map, and the preview it draws (in terrain metres).

## Screen pixels within which a handle is picked.
const PICK_PX := 10.0
const HANDLE_COLOR := Color(0.1, 0.45, 1.0)
const HOVER_COLOR := Color(1.0, 0.55, 0.0)

## Name shown on the tool button.
var title := ""
var icon: Texture2D
## Mouse and key help shown in the bottom bar.
var hints := PackedStringArray()
var editor: TerrainEditor
## Last mouse position over the map, terrain metres.
var mouse_m := Vector2.INF


func _init(p_editor: TerrainEditor) -> void:
	editor = p_editor


## Fill [param box] with the tool's options.
func build_options(_box: Container) -> void:
	pass


## Text for the info tab (BBCode).
func info() -> String:
	return ""


## Handle a mouse event at [param pos_m]; true if used.
func mouse(_event: InputEvent, _pos_m: Vector2) -> bool:
	return false


## Handle a key press; true if used.
func key(_event: InputEventKey) -> bool:
	return false


## Draw the preview on [param canvas] in terrain metres.
func draw(_canvas: Control) -> void:
	pass


## The tool is put down: drop anything half done.
func deactivate() -> void:
	pass


## Terrain metres within which a handle is picked at the current zoom.
func pick_m() -> float:
	return PICK_PX * editor.view.metres_per_pixel()


## Size of a handle drawn at the current zoom, in terrain metres.
func handle_m() -> float:
	return 4.0 * editor.view.metres_per_pixel()


## A labelled slider in [param box] from [param lo] to [param hi]; [param changed] gets the value.
static func slider(
	box: Container, text: String, lo: float, hi: float, step: float, value: float, changed: Callable
) -> HSlider:
	var label := Label.new()
	label.text = text
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.value_changed.connect(changed)
	var shown := Label.new()
	shown.text = str(value)
	s.value_changed.connect(func(v: float) -> void: shown.text = str(v))
	var head := HBoxContainer.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(label)
	head.add_child(shown)
	box.add_child(head)
	box.add_child(s)
	return s


## A row of buttons in [param box], one per name in [param names], [param current] pressed;
## [param picked] gets the index of the one pressed.
static func mode_bar(box: Container, names: Array[String], current: int, picked: Callable) -> void:
	EditorShell.section(box, "Mode")
	var row := HFlowContainer.new()
	var group := ButtonGroup.new()
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(picked.bind(i))
		row.add_child(b)
	box.add_child(row)


## A list of the brushes of [param type] in [param box]; [param picked] gets the brush id.
static func brush_list(
	box: Container,
	brushes: Dictionary[String, TerrainBrush],
	type: TerrainBrush.FeatureType,
	selected: String,
	picked: Callable
) -> ItemList:
	EditorShell.section(box, "Feature Brush")
	var list := ItemList.new()
	list.custom_minimum_size.y = 200
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ids := brushes.keys()
	ids.sort_custom(
		func(a: String, b: String) -> bool: return brushes[a].legend_title < brushes[b].legend_title
	)
	for id: String in ids:
		if brushes[id].feature_type != type:
			continue
		var i := list.add_item(brushes[id].legend_title)
		list.set_item_metadata(i, id)
		if id == selected:
			list.select(i)
	list.item_selected.connect(func(i: int) -> void: picked.call(list.get_item_metadata(i)))
	box.add_child(list)
	return list


## What [param b] is and how it slows units, for the info tab.
static func brush_info(b: TerrainBrush) -> String:
	if b == null:
		return "Pick a brush."
	return (
		"[b]%s[/b]\nTracked: x%.2f\nWheeled: x%.2f\nFoot: x%.2f"
		% [b.legend_title, b.mv_tracked, b.mv_wheeled, b.mv_foot]
	)

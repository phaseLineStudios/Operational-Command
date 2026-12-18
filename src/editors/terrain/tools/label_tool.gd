class_name LabelTool
extends PlaceTool
## Prints place names and other text on the map.

var text := "Label"
var font_size := 16
var rotation_deg := 0.0


func _init(p_editor: TerrainEditor) -> void:
	super(p_editor)
	title = "Label"
	map_layer = &"Labels"
	icon = preload("res://assets/textures/ui/editors_label_tool.png")
	hints = PackedStringArray(["LMB - Place / drag", "Backspace - Delete hovered"])


func build_options(box: Container) -> void:
	var label := Label.new()
	label.text = "Text"
	box.add_child(label)
	var edit := LineEdit.new()
	edit.text = text
	edit.text_changed.connect(func(t: String) -> void: text = t)
	box.add_child(edit)
	slider(box, "Font size", 8, 96, 1, font_size, func(v: float) -> void: font_size = roundi(v))
	slider(
		box, "Rotation (°)", -180, 180, 1, rotation_deg, func(v: float) -> void: rotation_deg = v
	)


func info() -> String:
	return "Place map labels."


func features() -> Array:
	return editor.data.labels


func make(pos_m: Vector2) -> Resource:
	if text.strip_edges() == "":
		editor.shell.notify("Type the label text first")
		return null
	var l := TerrainLabel.new()
	l.text = text
	l.pos = pos_m
	l.size = font_size
	l.rot = rotation_deg
	return l


func reach_m(f: Resource) -> float:
	return reach_of(f as TerrainLabel, pick_m())


## How far from [param l] it is picked: its text size, at least [param pick].
static func reach_of(l: TerrainLabel, pick: float) -> float:
	return maxf(l.size, pick)

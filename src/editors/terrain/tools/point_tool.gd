class_name PointTool
extends PlaceTool
## Places map symbols (buildings, bridges, towers) with the chosen point brush, scale and rotation.

var brush_id := ""
var symbol_scale := 1.0
var rotation_deg := 0.0


func _init(p_editor: TerrainEditor) -> void:
	super(p_editor)
	title = "Point"
	icon = preload("res://assets/textures/ui/editors_point_tool.png")
	hints = PackedStringArray(["LMB - Place / drag", "Backspace - Delete hovered"])


func build_options(box: Container) -> void:
	brush_list(box, editor.brushes, TerrainBrush.FeatureType.POINT, brush_id, _pick_brush)
	slider(box, "Symbol scale", 0.1, 4, 0.1, symbol_scale, func(v: float) -> void: symbol_scale = v)
	slider(
		box, "Rotation (°)", -180, 180, 1, rotation_deg, func(v: float) -> void: rotation_deg = v
	)


func info() -> String:
	return brush_info(editor.brushes.get(brush_id) as TerrainBrush)


func features() -> Array:
	return editor.data.points


func make(pos_m: Vector2) -> Resource:
	if brush_id == "":
		editor.shell.notify("Pick a brush first")
		return null
	var p := TerrainPoint.new()
	p.brush_id = brush_id
	p.pos = pos_m
	p.scale = symbol_scale
	p.rot = rotation_deg
	return p


func reach_m(f: Resource) -> float:
	var b: TerrainBrush = editor.brushes.get(f.get("brush_id"))
	var size := (f as TerrainPoint).footprint(b.symbol_size_m if b else 10.0)
	return maxf(maxf(size.x, size.y) * 0.5, pick_m())


func _pick_brush(id: String) -> void:
	brush_id = id
	editor.show_info()

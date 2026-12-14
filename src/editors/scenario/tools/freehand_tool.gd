class_name FreehandTool
extends ScenarioTool
## Draws lines by hand on the map; each drag is one stroke.

## Screen pixels between sampled points.
const SPACING_PX := 3.0

var color := Color.BLACK
var width_px := 3.0
var opacity := 1.0
var _points := PackedVector2Array()


func _init(p_editor: ScenarioEditor) -> void:
	super(p_editor)
	hints = PackedStringArray(["LMB drag - Draw", "RMB / Esc - Done"])


func mouse(event: InputEvent, pos_m: Vector2) -> bool:
	if super(event, pos_m):
		return true
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_points = PackedVector2Array([pos_m])
		elif _points.size() >= 2:
			var stroke := DrawingStroke.new()
			stroke.points_m = _points
			stroke.color = color
			stroke.width_px = width_px
			stroke.opacity = opacity
			editor.add_drawing("Draw stroke", stroke)
			_points = PackedVector2Array()
		else:
			_points = PackedVector2Array()
		return true
	if event is InputEventMouseMotion and not _points.is_empty():
		if _points[-1].distance_to(pos_m) >= SPACING_PX * editor.view.metres_per_pixel():
			_points.append(pos_m)
			editor.view.redraw_overlay()
		return true
	return false


func draw(canvas: Control, mpp: float) -> void:
	if _points.size() >= 2:
		var c := color
		c.a *= opacity
		canvas.draw_polyline(_points, c, width_px)
	elif mouse_m.is_finite():
		canvas.draw_circle(mouse_m, width_px * 0.5 + mpp, color)


func deactivate() -> void:
	_points = PackedVector2Array()

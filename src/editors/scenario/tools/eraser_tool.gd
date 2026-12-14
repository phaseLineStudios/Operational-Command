class_name EraserTool
extends ScenarioTool
## Deletes the drawing under the mouse with a click.

## Screen pixels around the mouse that count as under it.
const RADIUS_PX := 10.0


func _init(p_editor: ScenarioEditor) -> void:
	super(p_editor)
	hints = PackedStringArray(["LMB - Erase", "RMB / Esc - Done"])


func mouse(event: InputEvent, pos_m: Vector2) -> bool:
	if super(event, pos_m):
		return true
	editor.view.redraw_overlay()
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var at := drawing_at(editor.doc_data(), pos_m, RADIUS_PX * editor.view.metres_per_pixel())
		if at >= 0:
			editor.edit("Erase drawing", func() -> void: editor.doc_data().drawings.remove_at(at))
		return true
	return event is InputEventMouseMotion


## Index of the top-most drawing within [param reach_m] of [param pos_m], or -1.
static func drawing_at(data: ScenarioData, pos_m: Vector2, reach_m: float) -> int:
	for i in range(data.drawings.size() - 1, -1, -1):
		var stroke := data.drawings[i] as DrawingStroke
		var stamp := data.drawings[i] as DrawingStamp
		if stroke:
			for j in range(1, stroke.points_m.size()):
				var near := Geometry2D.get_closest_point_to_segment(
					pos_m, stroke.points_m[j - 1], stroke.points_m[j]
				)
				if near.distance_to(pos_m) <= reach_m + stroke.width_px * 0.5:
					return i
		elif stamp and stamp.position_m.distance_to(pos_m) <= maxf(reach_m, stamp_radius(stamp)):
			return i
	return -1


## Half the size of [param stamp] on the map, in metres.
static func stamp_radius(stamp: DrawingStamp) -> float:
	if not ResourceLoader.exists(stamp.texture_path):
		return 0.0
	var tex: Texture2D = load(stamp.texture_path)
	return maxf(tex.get_width(), tex.get_height()) * stamp.scale * 0.5


func draw(canvas: Control, mpp: float) -> void:
	if mouse_m.is_finite():
		canvas.draw_arc(mouse_m, RADIUS_PX * mpp, 0, TAU, 24, Color(1, 0.3, 0.3, 0.8), 2 * mpp)

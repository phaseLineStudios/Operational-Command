class_name BoundariesDiagram
extends MarginPart
## The boundaries diagram: the sheet in miniature with its water and the boundaries drawn on it,
## and the country.


func _draw() -> void:
	if model == null:
		return
	var fs := small_size()
	_text("BOUNDARIES", Vector2(size.x * 0.5, heading_size()), text_size, 0.5, true)
	var area := model.size_m()
	var room := Rect2(0, heading_size() + fs, size.x, size.y - heading_size() - fs * 3.0)
	var k := minf(room.size.x / area.x, room.size.y / area.y)
	var box := Rect2(room.position + (room.size - area * k) * 0.5, area * k)
	draw_set_transform(box.position, 0.0, Vector2.ONE * k)
	for a in model.areas():
		if a.brush.legend_group == TerrainBrush.LegendGroup.DRAINAGE:
			draw_colored_polygon(a.polygon, Color(0.62, 0.78, 0.93))
	for l in model.lines():
		var group := l.brush.legend_group
		if group == TerrainBrush.LegendGroup.DRAINAGE:
			draw_polyline(l.line.points, BLUE, 1.0 / k)
		elif group == TerrainBrush.LegendGroup.BOUNDARIES:
			_dashed_strip(l.line.points, 1.4 / k, 8.0 / k)
	draw_set_transform(Vector2.ZERO)
	draw_rect(box, INK, false, 1.0)
	if model.data.country != "":
		_paragraph(
			model.data.country,
			Vector2(box.position.x, box.get_center().y),
			box.size.x,
			fs,
			INK,
			HORIZONTAL_ALIGNMENT_CENTER
		)
	var note := "Boundary representation is not necessarily authoritative."
	_text(note, Vector2(size.x * 0.5, size.y - fs * 0.5), roundi(fs * 0.8), 0.5)


func _dashed_strip(points: PackedVector2Array, width: float, dash: float) -> void:
	for i in range(1, points.size()):
		draw_dashed_line(points[i - 1], points[i], INK, width, dash)

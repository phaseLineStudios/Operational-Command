class_name ElevationGuide
extends MarginPart
## The elevation guide: the sheet in miniature, in grey bands of low, medium and high ground,
## with its water, its spot heights and the grid's kilometre lines numbered round it.

## Band greys, lowest first.
const TINTS: Array[Color] = [Color(1, 1, 1), Color(0.86, 0.86, 0.86), Color(0.7, 0.7, 0.7)]
## Band names, lowest first.
const NAMES: Array[String] = ["Low", "Medium", "High"]
## Most samples along the miniature's longer side.
const SAMPLES := 128

var _texture: ImageTexture
# Lower bound of each band in metres, lowest first.
var _bands: Array[int] = []


## Lower bounds of up to [param count] bands from [param low] to [param high] m, on multiples of
## [param step] m.
static func band_floors(low: float, high: float, step: int, count: int) -> Array[int]:
	var out: Array[int] = []
	var s := maxi(1, step)
	var size_m := maxi(s, ceili((high - low) / count / s) * s)
	var floor_m := floori(low / s) * s
	while floor_m <= high and out.size() < count:
		out.append(floor_m)
		floor_m += size_m
	return out


func _rebuild() -> void:
	_texture = null
	_bands.clear()
	if model == null:
		return
	var area := model.size_m()
	var px := Vector2i((area / maxf(area.x, area.y) * SAMPLES).max(Vector2.ONE))
	var heights := PackedFloat32Array()
	var low := INF
	var high := -INF
	for y in px.y:
		for x in px.x:
			var h := model.elevation_m_at((Vector2(x, y) + Vector2.ONE * 0.5) * area / Vector2(px))
			heights.append(h)
			low = minf(low, h)
			high = maxf(high, h)
	_bands = band_floors(low, high, model.data.contour_interval_m, TINTS.size())
	var img := Image.create(px.x, px.y, false, Image.FORMAT_RGB8)
	for i in heights.size():
		img.set_pixel(i % px.x, i / px.x, TINTS[_band(heights[i])])
	_texture = ImageTexture.create_from_image(img)


func _draw() -> void:
	if _texture == null:
		return
	var fs := small_size()
	var small := roundi(fs * 0.8)
	_text("ELEVATION GUIDE", Vector2(size.x * 0.5, heading_size()), text_size, 0.5, true)
	var area := model.size_m()
	var room := Rect2(
		fs * 2.2, heading_size() + fs, size.x - fs * 2.4, size.y - heading_size() - fs * 4.6
	)
	var k := minf(room.size.x / area.x, room.size.y / area.y)
	var box := Rect2(room.position + Vector2((room.size.x - area.x * k) * 0.5, 0), area * k)
	draw_texture_rect(_texture, box, false)
	draw_set_transform(box.position, 0.0, Vector2.ONE * k)
	for a in model.areas():
		if a.brush.legend_group == TerrainBrush.LegendGroup.DRAINAGE:
			draw_colored_polygon(a.polygon, Color(0.45, 0.62, 0.86))
	for l in model.lines():
		if l.brush.legend_group == TerrainBrush.LegendGroup.DRAINAGE:
			draw_polyline(l.line.points, BLUE, 1.0 / k)
	draw_set_transform(Vector2.ZERO)
	var t := model.data
	for axis in 2:  # kilometre lines, numbered like the sheet's grid
		var i := posmod(-(t.grid_start_x if axis == 0 else t.grid_start_y), 10)
		while i * MapGrid.SQUARE_M < area[axis]:
			var at := i * MapGrid.SQUARE_M * k
			var n := "%03d" % posmod((t.grid_start_x if axis == 0 else t.grid_start_y) + i, 1000)
			if axis == 0:
				var x := box.position.x + at
				draw_line(Vector2(x, box.position.y), Vector2(x, box.end.y), INK, 0.6)
				_text(n.substr(0, 2), Vector2(x, box.end.y + fs * 1.1), small, 0.5)
			else:
				var y := box.position.y + at
				draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), INK, 0.6)
				_text(n.substr(0, 2), Vector2(box.position.x - fs * 0.3, y + fs * 0.3), small, 1.0)
			i += 10
	for p in t.points:  # the sheet's spot heights
		var b := model.find_brush(p.brush_id)
		if b and b.label_elevation and b.legend_group == TerrainBrush.LegendGroup.RELIEF:
			var at := box.position + p.pos * k
			draw_circle(at, maxf(1.0, fs * 0.14), INK)
			_text(
				str(roundi(model.elevation_m_at(p.pos))), at + Vector2(fs * 0.25, -fs * 0.15), small
			)
	draw_rect(box, INK, false, 1.0)
	var key_w := minf(box.size.x, fs * 12.0)
	var key := Rect2(
		Vector2(box.get_center().x - key_w * 0.5, size.y - fs * 1.3), Vector2(key_w, fs * 0.9)
	)
	for i in _bands.size():
		var cell := Rect2(
			key.position + Vector2(key_w / _bands.size() * i, 0),
			Vector2(key_w / _bands.size(), key.size.y)
		)
		draw_rect(cell, TINTS[i])
		draw_rect(cell, INK, false, 0.8)
		_text(
			NAMES[i] if _bands.size() == 3 else str(_bands[i]),
			cell.get_center() + Vector2(0, -fs * 0.8),
			small,
			0.5
		)


func _band(h: float) -> int:
	var b := 0
	while b + 1 < _bands.size() and h >= _bands[b + 1]:
		b += 1
	return b

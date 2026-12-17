class_name ElevationGuide
extends MarginPart
## The elevation guide: the sheet in miniature, tinted in elevation bands, with each band's
## range and the sheet's highest point.

## Band tints, lowest first.
const TINTS: Array[Color] = [
	Color(0.97, 0.95, 0.89),
	Color(0.89, 0.83, 0.71),
	Color(0.79, 0.69, 0.54),
	Color(0.67, 0.55, 0.41),
]
## Most samples along the miniature's longer side.
const SAMPLES := 96

var _texture: ImageTexture
# Lower bound of each band in metres, lowest first.
var _bands: Array[int] = []
var _highest := 0.0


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
	_highest = -INF
	for y in px.y:
		for x in px.x:
			var h := model.elevation_m_at((Vector2(x, y) + Vector2.ONE * 0.5) * area / Vector2(px))
			heights.append(h)
			low = minf(low, h)
			_highest = maxf(_highest, h)
	_bands = band_floors(low, _highest, model.data.contour_interval_m, TINTS.size())
	var img := Image.create(px.x, px.y, false, Image.FORMAT_RGB8)
	for i in heights.size():
		img.set_pixel(i % px.x, i / px.x, TINTS[_band(heights[i])])
	_texture = ImageTexture.create_from_image(img)


func _draw() -> void:
	if _texture == null:
		return
	var fs := small_size()
	_text("ELEVATION GUIDE", Vector2(size.x * 0.5, fs), fs, 0.5, true)
	var key_h := (_bands.size() + 1) * fs * 1.25 + fs * 0.6
	var room := Vector2(size.x, size.y - fs * 1.6 - key_h)
	var mini := (
		Vector2(_texture.get_size())
		* minf(room.x / _texture.get_width(), room.y / _texture.get_height())
	)
	var box := Rect2(Vector2((size.x - mini.x) * 0.5, fs * 1.6), mini)
	draw_texture_rect(_texture, box, false)
	draw_rect(box, INK, false, 1.0)
	var y := box.end.y + fs * 1.3
	for i in range(_bands.size() - 1, -1, -1):
		var swatch := Rect2(box.position.x, y - fs * 0.8, fs * 1.4, fs * 0.9)
		draw_rect(swatch, TINTS[i])
		draw_rect(swatch, INK, false, 0.8)
		var top := "" if i == _bands.size() - 1 else " - %d" % _bands[i + 1]
		var text := ("Over %d" % _bands[i]) if top == "" else "%d%s" % [_bands[i], top]
		_text(text + " m", Vector2(swatch.end.x + fs * 0.4, y), fs)
		y += fs * 1.25
	_text("Highest point %d m" % roundi(_highest), Vector2(box.position.x, y), fs)


func _band(h: float) -> int:
	var b := 0
	while b + 1 < _bands.size() and h >= _bands[b + 1]:
		b += 1
	return b

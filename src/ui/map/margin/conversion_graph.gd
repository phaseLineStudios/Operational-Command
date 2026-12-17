class_name ConversionGraph
extends MarginPart
## The conversion graph: one scale of metres against feet over the sheet's range of elevation,
## to read the sheet's metres in feet.

## Feet in a metre.
const FEET_PER_M := 3.2808


## The metres the graph runs over for ground from [param low] to [param high] m: whole hundreds,
## at least 300 m.
static func span(low: float, high: float) -> Vector2i:
	var a := floori(low / 100.0) * 100
	var b := maxi(ceili(high / 100.0) * 100, a + 300)
	return Vector2i(a, b)


func _draw() -> void:
	if model == null:
		return
	var fs := small_size()
	_text("CONVERSION GRAPH", Vector2(size.x * 0.5, heading_size()), text_size, 0.5, true)
	_text("(1 metre = 3.28 feet)", Vector2(size.x * 0.5, heading_size() + fs * 1.3), fs, 0.5)
	var lows := _range()
	var m := span(lows.x, lows.y)
	var x := size.x * 0.45
	var top := heading_size() + fs * 3.6
	var bottom := size.y - fs * 0.8
	_text("Metres", Vector2(x - fs * 0.6, top - fs * 0.9), fs, 1.0)
	_text("Feet", Vector2(x + fs * 0.6, top - fs * 0.9), fs, 0.0)
	draw_line(Vector2(x, top), Vector2(x, bottom), INK, 1.2)
	var per_m := (bottom - top) / float(m.y - m.x)
	var step_m := 10 if m.y - m.x <= 300 else 20
	for v in range(m.x, m.y + 1, step_m):
		var y := bottom - (v - m.x) * per_m
		var major := v % 100 == 0
		draw_line(Vector2(x - fs * (0.7 if major else 0.35), y), Vector2(x, y), INK, 0.8)
		if major:
			_text(str(v), Vector2(x - fs * 0.9, y + fs * 0.35), fs, 1.0, true)
	var ft0 := ceili(m.x * FEET_PER_M / 100.0) * 100
	for ft in range(ft0, int(m.y * FEET_PER_M) + 1, 100):
		var y := bottom - (ft / FEET_PER_M - m.x) * per_m
		draw_line(Vector2(x, y), Vector2(x + fs * 0.5, y), INK, 0.8)
		_text(str(ft), Vector2(x + fs * 0.8, y + fs * 0.35), roundi(fs * 0.85))


# The sheet's lowest and highest ground, in metres.
func _range() -> Vector2:
	var area := model.size_m()
	var lo := INF
	var hi := -INF
	for y in 16:
		for x in 16:
			var h := model.elevation_m_at((Vector2(x, y) + Vector2.ONE * 0.5) * area / 16.0)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return Vector2(lo, hi)

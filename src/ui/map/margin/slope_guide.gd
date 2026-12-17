class_name SlopeGuide
extends MarginPart
## The slope guide: how far apart adjacent contours lie on this sheet for each slope. Map px are
## ground metres, so the gap for a slope is the contour interval over its tangent.

## Slopes the guide marks, in degrees.
const SLOPES: Array[float] = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0, 15.0, 20.0, 30.0, 45.0]


## Gap in map px between adjacent contours [param interval_m] apart on a [param deg] slope.
static func gap_px(interval_m: float, deg: float) -> float:
	return interval_m / tan(deg_to_rad(deg))


func _draw() -> void:
	if model == null:
		return
	var fs := small_size()
	var title_y := float(fs)
	_text("SLOPE GUIDE", Vector2(size.x * 0.5, title_y), fs, 0.5, true)
	var base := size.y - fs * 3.4
	var room := base - title_y - fs * 1.0
	var interval := float(maxi(1, model.data.contour_interval_m))
	var marks: Array[float] = []
	for deg in SLOPES:
		if gap_px(interval, deg) <= room:
			marks.append(deg)
	if marks.is_empty():
		return
	var step := size.x * 0.8 / maxf(1.0, marks.size() - 1)
	var x0 := size.x * 0.1
	var curve := PackedVector2Array()
	for i in marks.size():
		var x := x0 + step * i
		var top := Vector2(x, base - gap_px(interval, marks[i]))
		draw_line(Vector2(x, base), top, INK, 0.8)
		curve.append(top)
		_text("%d°" % marks[i], Vector2(x, base + fs * 1.1), fs, 0.5)
	draw_line(Vector2(x0, base), Vector2(x0 + step * (marks.size() - 1), base), INK, 1.0)
	draw_polyline(curve, INK, 1.2, true)
	var note := "MEASURE THE GAP BETWEEN ADJACENT CONTOURS UP FROM THE BASE LINE"
	_text(note, Vector2(size.x * 0.5, base + fs * 2.5), roundi(fs * 0.85), 0.5)

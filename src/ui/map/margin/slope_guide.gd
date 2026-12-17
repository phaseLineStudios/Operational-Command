class_name SlopeGuide
extends MarginPart
## The slope guide, a ladder as on the reference sheet: each rung is as wide as the gap between
## index contours on a slope (AC), split into the gaps between contours (AB), steep slopes at
## the top; percent on the left, degrees on the right. Map px are ground metres, so a rung is
## the true gap on this sheet.

## Rungs on the ladder.
const RUNGS := 9

## The map's contour layer, which says how often an index contour comes.
var contours: ContourLayer


## Gap in map px between contours [param interval_m] apart on a slope of [param percent] %.
static func gap_px(interval_m: float, percent: float) -> float:
	return interval_m / (percent / 100.0)


## The gentlest slope in whole percent whose index contour gap fits [param width_px].
static func gentlest(index_m: float, width_px: float) -> int:
	return maxi(1, ceili(index_m / width_px * 100.0))


func _draw() -> void:
	if model == null:
		return
	var fs := small_size()
	var small := roundi(fs * 0.8)
	_text("SLOPE GUIDE", Vector2(size.x * 0.5, heading_size()), text_size, 0.5, true)
	var interval := float(maxi(1, model.data.contour_interval_m))
	var per_index := interval * (contours.index_every if contours else 5)
	var room := size.x - fs * 6.0
	var low := gentlest(per_index, room)
	var step := maxi(1, roundi(low * 0.25))
	var top := heading_size() + fs * 2.6
	var bottom := size.y - fs * 4.2
	_text("PERCENT", Vector2(fs * 0.2, top - fs * 0.9), small)
	_text("DEGREE", Vector2(size.x - fs * 0.2, top - fs * 0.9), small, 1.0)
	var cx := size.x * 0.5
	var ends: Array[PackedVector2Array] = []
	for i in RUNGS:
		var pct := low + step * (RUNGS - 1 - i)
		var y := lerpf(top, bottom, float(i) / (RUNGS - 1))
		var half := gap_px(per_index, pct) * 0.5
		var a := Vector2(cx - half, y)
		draw_line(a, Vector2(cx + half, y), INK, 0.8)
		var cuts := PackedVector2Array()
		for k in 6:
			cuts.append(a + Vector2(half * 2.0 * k / 5.0, 0.0))
		ends.append(cuts)
		_text("%d%%" % pct, Vector2(a.x - fs * 0.3, y + fs * 0.3), small, 1.0)
		var deg := rad_to_deg(atan(pct / 100.0))
		_text("%.1f°" % deg, Vector2(cx + half + fs * 0.3, y + fs * 0.3), small)
	for k in 6:  # the uprights joining each rung's divisions
		var up := PackedVector2Array()
		for cuts in ends:
			up.append(cuts[k])
		draw_polyline(up, INK, 0.8 if k in [0, 5] else 0.5, true)
	var base: PackedVector2Array = ends[ends.size() - 1]
	for mark: Array in [[0, "A"], [1, "B"], [5, "C"]]:
		var k: int = mark[0]
		var letter: String = mark[1]
		draw_line(base[k], base[k] + Vector2(0, fs * 0.6), INK, 0.6)
		_text(letter, base[k] + Vector2(0, fs * 1.5), small, 0.5)
	_text("AB—DISTANCE BETWEEN CONTOURS", Vector2(0, size.y - fs * 1.3), small)
	_text("AC—DISTANCE BETWEEN INDEX CONTOURS", Vector2(0, size.y - fs * 0.2), small)

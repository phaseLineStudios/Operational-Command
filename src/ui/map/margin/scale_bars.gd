class_name ScaleBars
extends MarginPart
## The sheet's scale and its bar scales in metres, statute miles and nautical miles, at the
## sheet's own scale (one map px is one metre on the ground, so a bar measures this sheet
## wherever it is printed), then the elevation unit and the contour interval.

## Bars: unit name, metres per unit, division lengths to choose from (in units), and how many
## parts the extension left of zero is split into.
const BARS: Array[Array] = [
	["Metres", 1.0, [10.0, 20.0, 25.0, 50.0, 100.0, 200.0, 250.0, 500.0, 1000.0], 10],
	["Statute Miles", 1609.344, [0.03125, 0.0625, 0.125, 0.25, 0.5, 1.0], 4],
	["Nautical Miles", 1852.0, [0.03125, 0.0625, 0.125, 0.25, 0.5, 1.0], 4],
]

## Scale text printed over the bars ("1:4,400").
var scale_text := ""


## The longest bar that fits [param width_px]: (division in units, divisions right of zero),
## or (0, 0) if none does. Every bar has one more division, split up, left of zero.
static func fit_bar(metres_per_unit: float, divisions: Array, width_px: float) -> Vector2:
	var best := Vector2.ZERO
	var best_len := 0.0
	for n: int in [5, 4, 3, 2]:
		for d: float in divisions:
			var length: float = (n + 1) * d * metres_per_unit
			if length <= width_px and length > best_len + 0.5:
				best = Vector2(d, n)
				best_len = length
	return best


## A distance in units as printed on a bar: whole numbers plain, miles in fractions.
static func unit_text(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(roundi(v))
	var parts := roundi(absf(v) * 32.0)
	var den := 32
	while parts % 2 == 0 and den > 1:
		parts /= 2
		den /= 2
	@warning_ignore("integer_division")
	var whole := parts / den
	var frac := "%d/%d" % [parts % den, den]
	return frac if whole == 0 else "%d %s" % [whole, frac]


func _draw() -> void:
	if model == null:
		return
	var y := float(heading_size())
	_text("SCALE " + scale_text, Vector2(size.x * 0.5, y), heading_size(), 0.5, true)
	var fs := small_size()
	var bar_h := fs * 0.4
	var name_w := _width("Nautical Miles", fs) + fs
	var room := size.x - name_w - fs * 2.0
	y += fs * 2.4
	for bar in BARS:
		var unit_name: String = bar[0]
		var unit_m: float = bar[1]
		var divisions: Array = bar[2]
		var parts: int = bar[3]
		var fit := fit_bar(unit_m, divisions, room)
		if fit.y == 0:
			continue
		var div_px := fit.x * unit_m
		var zero := Vector2(fs * 1.5 + div_px, y)
		_bar(zero, fit, div_px, parts, bar_h)
		var end := zero.x + div_px * fit.y
		_text(unit_name, Vector2(end + fs * 0.8, y + bar_h), fs)
		y += fs * 2.6
	y += fs * 0.6
	_text("ELEVATIONS IN METRES", Vector2(size.x * 0.5, y), text_size, 0.5, true, RED)
	y = _next(y, text_size) + fs * 0.2
	var interval := "CONTOUR INTERVAL %d METRES" % model.data.contour_interval_m
	_text(interval, Vector2(size.x * 0.5, y), text_size, 0.5, true)


# One bar with its zero at [param zero]: [param fit].y divisions right of zero, one split into
# [param parts] left of it, labels above.
func _bar(zero: Vector2, fit: Vector2, div_px: float, parts: int, h: float) -> void:
	var fs := small_size()
	var left := zero.x - div_px
	for i in parts:
		var x := left + div_px * i / parts
		var cell := Rect2(x, zero.y, div_px / parts, h)
		draw_rect(cell, INK if i % 2 == 0 else Color.WHITE)
	for i in int(fit.y):
		draw_rect(Rect2(zero.x + div_px * i, zero.y, div_px, h), INK if i % 2 == 0 else Color.WHITE)
	draw_rect(Rect2(left, zero.y, div_px * (fit.y + 1), h), INK, false, 1.0)
	for i in range(-1, int(fit.y) + 1):
		var x := zero.x + div_px * i
		draw_line(Vector2(x, zero.y - fs * 0.3), Vector2(x, zero.y), INK, 1.0)
		_text(unit_text(absf(fit.x * i)), Vector2(x, zero.y - fs * 0.45), fs, 0.5)

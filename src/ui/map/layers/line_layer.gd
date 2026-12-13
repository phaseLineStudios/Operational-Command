class_name LineLayer
extends MapLayer
## Line features (roads, rivers, power lines ...): a casing in the brush's stroke
## colour under a core in its fill colour. Per z level, all casings are drawn
## before all cores, so crossing roads join cleanly.

## Smooth line edges.
@export var antialias: bool = true

# Lines sorted by brush z.
var _lines: Array[TerrainModel.Line] = []


func _rebuild() -> void:
	_lines.clear()
	if model == null:
		return
	_lines = model.lines().duplicate()
	_lines.sort_custom(
		func(a: TerrainModel.Line, b: TerrainModel.Line) -> bool:
			return a.brush.z_index < b.brush.z_index
	)


func _draw() -> void:
	var i := 0
	while i < _lines.size():
		var z := _lines[i].brush.z_index
		var end := i
		while end < _lines.size() and _lines[end].brush.z_index == z:
			end += 1
		for core: bool in [false, true]:
			for k in range(i, end):
				_draw_line(_lines[k], core)
		i = end


func _draw_line(l: TerrainModel.Line, core: bool) -> void:
	var b := l.brush
	var core_w := l.line.width_px if l.line.width_px > 0.0 else maxf(1.0, b.stroke_width_px)
	var width := core_w if core else core_w + 2.0 * b.stroke_width_px
	var color := b.fill_color if core else b.stroke_color
	if color.a <= 0.0:
		return
	var pts := _clamped(l.line.points)
	if l.line.closed:
		pts.append(pts[0])
	match b.draw_mode:
		TerrainBrush.DrawMode.DASHED:
			_dashed(pts, color, width, maxf(0.5, b.dash_px), maxf(0.5, b.gap_px))
		TerrainBrush.DrawMode.DOTTED:
			_dotted(pts, color, width, maxf(2.0, b.gap_px))
		_:
			draw_polyline(pts, color, width, antialias)


# Dashes of [param dash] px every [param dash] + [param gap] px, continuing across vertices.
func _dashed(pts: PackedVector2Array, color: Color, width: float, dash: float, gap: float) -> void:
	var period := dash + gap
	var s := 0.0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var seg := a.distance_to(pts[i])
		if seg <= 1e-6:
			continue
		var dir := (pts[i] - a) / seg
		var t := 0.0
		while t < seg:
			var phase := fmod(s + t, period)
			var run := minf(seg - t, (dash - phase) if phase < dash else (period - phase))
			if phase < dash:
				draw_line(a + dir * t, a + dir * (t + run), color, width, antialias)
			t += run
		s += seg


# Dots of [param width] diameter every [param step] px.
func _dotted(pts: PackedVector2Array, color: Color, width: float, step: float) -> void:
	var r := maxf(0.5, width * 0.5)
	var next := 0.0
	var s := 0.0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var seg := a.distance_to(pts[i])
		while next <= s + seg:
			draw_circle(
				a.lerp(pts[i], (next - s) / maxf(seg, 1e-6)), r, color, true, -1.0, antialias
			)
			next += step
		s += seg


func _clamped(points: PackedVector2Array) -> PackedVector2Array:
	var limit := model.size_m()
	var out := PackedVector2Array()
	for p in points:
		out.append(p.clamp(Vector2.ZERO, limit))
	return out

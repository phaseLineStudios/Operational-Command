class_name LineLayer
extends MapLayer
## Line features (roads, rivers, railways, boundaries ...): a casing in the brush's stroke
## colour under a core in its fill colour, the core dashed or dotted by its draw mode, then
## cross ticks and a centre line. Per z level, all casings are drawn before all cores, so
## crossing roads join cleanly. Where a line that carries traffic over water
## ([member TerrainBrush.bridge_capacity_tons]) crosses water, a bridge is drawn over it.

## Smooth line edges.
@export var antialias: bool = true
## Colour of bridge parapets.
@export var bridge_color: Color = Color(0.08, 0.07, 0.07)

# Lines sorted by brush z.
var _lines: Array[TerrainModel.Line] = []
# Bridges: [line, crossing (from, to) along it].
var _bridges: Array[Array] = []
# Water crossings found per road and water (key: hash of both), so a refresh only searches the
# roads that moved or the ground changed under.
var _crossings: Dictionary[int, Array] = {}


## The stretches (from, to) a [param pattern] (on, off, ... px; an "on" of 0 is a dot) draws
## along a line [param length] px long; a dot is a stretch of no length.
static func pattern_runs(length: float, pattern: PackedFloat32Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var period := 0.0
	for v in pattern:
		period += maxf(v, 0.0)
	if pattern.size() < 2 or period <= 0.0:
		return [Vector2(0.0, length)]
	if pattern.size() % 2 == 1:  # an odd pattern repeats twice, so on and off keep their turns
		pattern = pattern + pattern
	var s := 0.0
	var i := 0
	while s < length:
		var run := maxf(pattern[i % pattern.size()], 0.0)
		if i % 2 == 0:
			out.append(Vector2(s, minf(s + run, length)))
		s += run
		i += 1
	return out


func _rebuild() -> void:
	_lines.clear()
	_bridges.clear()
	if model == null:
		return
	_lines = _under_water_cut(model.lines())
	_lines.sort_custom(
		func(a: TerrainModel.Line, b: TerrainModel.Line) -> bool:
			return a.brush.z_index < b.brush.z_index
	)
	var water := _water_key()
	var found: Dictionary[int, Array] = {}
	for l in _lines:
		# roads only: a dam carries traffic too, but is no bridge
		if l.brush.bridge_capacity_tons > 0.0 and l.brush.road_bias < 1.0:
			var key := hash([water, l.line.points])
			var spans: Array = (
				_crossings[key] if _crossings.has(key) else model.water_crossings(l.line.points)
			)
			found[key] = spans
			for span: Vector2 in spans:
				_bridges.append([l, span])
	_crossings = found


# [param lines] with streams and rivers cut where open water (a lake, a river drawn as an area)
# covers them: on the sheet they run under it.
func _under_water_cut(lines: Array[TerrainModel.Line]) -> Array[TerrainModel.Line]:
	var water: Array[TerrainModel.Area] = []
	for a in model.areas():
		var drainage := a.brush.legend_group == TerrainBrush.LegendGroup.DRAINAGE
		if drainage and a.brush.movement_multiplier(Mobility.Profile.WHEELED) <= 0.0:
			water.append(a)
	var out: Array[TerrainModel.Line] = []
	for l in lines:
		if l.brush.legend_group != TerrainBrush.LegendGroup.DRAINAGE or water.is_empty():
			out.append(l)
			continue
		var parts: Array[PackedVector2Array] = [l.line.points]
		for a in water:
			if not a.bounds.intersects(l.bounds, true):
				continue
			var left: Array[PackedVector2Array] = []
			for part in parts:
				left.append_array(Geometry2D.clip_polyline_with_polygon(part, a.polygon))
			parts = left
		if parts.size() == 1 and parts[0] == l.line.points:
			out.append(l)
			continue
		for part in parts:
			var piece := TerrainModel.Line.new()
			piece.line = l.line.duplicate()
			piece.line.points = part
			piece.brush = l.brush
			piece.bounds = l.bounds
			out.append(piece)
	return out


# What decides where water is (every area, since a dry one on top hides water under it, and the
# water lines), as one number.
func _water_key() -> int:
	var parts: Array = []
	for s in model.data.surfaces:
		parts.append(s.brush_id)
		parts.append(s.points)
	for l in model.lines():
		if l.brush.movement_multiplier(Mobility.Profile.WHEELED) <= 0.0:
			parts.append(l.line.points)
	return hash(parts)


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
		for k in range(i, end):
			_draw_marks(_lines[k])
		i = end
	for bridge in _bridges:
		var line: TerrainModel.Line = bridge[0]
		var span: Vector2 = bridge[1]
		_draw_bridge(line, span)


func _core_width(l: TerrainModel.Line) -> float:
	return l.line.width_px if l.line.width_px > 0.0 else maxf(1.0, l.brush.stroke_width_px)


func _draw_line(l: TerrainModel.Line, core: bool) -> void:
	var b := l.brush
	var core_w := _core_width(l)
	var width := core_w if core else core_w + 2.0 * b.stroke_width_px
	var color := b.fill_color if core else b.stroke_color
	if color.a <= 0.0:
		return
	var pts := _points(l)
	# a casing stays solid under a patterned core; a line with no core is patterned itself
	if not core and b.fill_color.a > 0.0:
		draw_polyline(pts, color, width, antialias)
		return
	var pattern := _pattern(b)
	if pattern.is_empty():
		draw_polyline(pts, color, width, antialias)
		return
	for run in pattern_runs(TerrainModel.polyline_length(pts), pattern):
		if run.y - run.x < 0.01:
			draw_circle(_at(pts, run.x), maxf(0.5, width * 0.5), color, true, -1.0, antialias)
		else:
			draw_polyline(TerrainModel.slice_polyline(pts, run.x, run.y), color, width, antialias)


# Cross ticks and the centre line, over the core.
func _draw_marks(l: TerrainModel.Line) -> void:
	var b := l.brush
	var pts := _points(l)
	var color := b.fill_color if b.fill_color.a > 0.0 else b.stroke_color
	if b.tick_spacing_px > 0.0:
		var length := TerrainModel.polyline_length(pts)
		var s := b.tick_spacing_px * 0.5
		while s < length:
			var at := _at(pts, s)
			var side := _at(pts, minf(s + 0.5, length)) - _at(pts, maxf(s - 0.5, 0.0))
			side = side.normalized().orthogonal() * b.tick_length_px
			draw_line(at if b.tick_one_side else at - side, at + side, color, 1.0, antialias)
			s += b.tick_spacing_px
	if b.centre_color.a > 0.0:
		draw_polyline(pts, b.centre_color, b.centre_width_px, antialias)


# A bridge over (from, to) along [param l]: the road carried across, its parapets either side,
# their ends flared.
func _draw_bridge(l: TerrainModel.Line, span: Vector2) -> void:
	var deck := TerrainModel.slice_polyline(l.line.points, span.x, span.y)
	if deck.size() < 2:
		return
	var b := l.brush
	var half := _core_width(l) * 0.5 + b.stroke_width_px + 1.5
	draw_polyline(deck, b.fill_color if b.fill_color.a > 0.0 else Color.WHITE, half * 2.0 - 3.0)
	for sgn: float in [-1.0, 1.0]:
		var side := PackedVector2Array()
		for i in deck.size():
			var dir := deck[mini(i + 1, deck.size() - 1)] - deck[maxi(i - 1, 0)]
			side.append(deck[i] + dir.normalized().orthogonal() * half * sgn)
		draw_polyline(side, bridge_color, 1.2, antialias)
		for end: int in [0, side.size() - 1]:  # flared ends
			var inward := (deck[1] - deck[0]) if end == 0 else (deck[end - 1] - deck[end])
			var out := (side[end] - deck[end]).normalized()
			draw_line(
				side[end],
				side[end] - inward.normalized() * 3.0 + out * 3.0,
				bridge_color,
				1.2,
				antialias
			)


func _pattern(b: TerrainBrush) -> PackedFloat32Array:
	match b.draw_mode:
		TerrainBrush.DrawMode.DASHED:
			return PackedFloat32Array([maxf(0.5, b.dash_px), maxf(0.5, b.gap_px)])
		TerrainBrush.DrawMode.DOTTED:
			return PackedFloat32Array([0.0, maxf(2.0, b.gap_px)])
		TerrainBrush.DrawMode.PATTERN:
			return b.dash_pattern
	return PackedFloat32Array()


func _points(l: TerrainModel.Line) -> PackedVector2Array:
	var pts := _clamped(l.line.points)
	if l.line.closed:
		pts.append(pts[0])
	return pts


# The point [param s] px along [param pts].
func _at(pts: PackedVector2Array, s: float) -> Vector2:
	var along := 0.0
	for i in range(1, pts.size()):
		var seg := pts[i - 1].distance_to(pts[i])
		if along + seg >= s and seg > 0.0:
			return pts[i - 1].lerp(pts[i], (s - along) / seg)
		along += seg
	return pts[pts.size() - 1]


func _clamped(points: PackedVector2Array) -> PackedVector2Array:
	var limit := model.size_m()
	var out := PackedVector2Array()
	for p in points:
		out.append(p.clamp(Vector2.ZERO, limit))
	return out

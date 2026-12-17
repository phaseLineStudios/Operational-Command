class_name TerrainModel
extends RefCounted
## Read-only queries over one map: heights and which terrain feature is where.
##
## Built from a [TerrainData] plus its brushes, so the domain never touches the
## content service. Features whose brush is unknown are left out and listed in
## [member missing_brushes]. Call [method refresh] after the terrain changes.

## Side of the spatial index cells, in metres.
const INDEX_CELL_M := 200.0
## Lines are sampled this often when looking for water under them.
const WATER_STEP_M := 2.0
## A stream line counts as water this far either side of it.
const STREAM_HALF_M := 4.0
## A water crossing reaches this far onto each bank.
const CROSSING_PAD_M := 3.0


## An area feature prepared for point queries.
class Area:
	extends RefCounted

	## The surface this area came from.
	var surface: TerrainSurface
	var brush: TerrainBrush
	## Polygon without a repeated closing point.
	var polygon: PackedVector2Array
	var bounds: Rect2
	## Position in [member TerrainData.surfaces]; breaks ties between equal z.
	var order: int


## A line feature prepared for distance queries.
class Line:
	extends RefCounted

	## The line this came from.
	var line: TerrainLine
	var brush: TerrainBrush
	var bounds: Rect2


## The map this model reads.
var data: TerrainData
## Brush ids used by the map that were not supplied.
var missing_brushes: Array[String] = []

var _brushes: Dictionary[String, TerrainBrush]
var _areas: Array[Area] = []
var _lines: Array[Line] = []
var _area_index: Dictionary[Vector2i, Array] = {}
# Line segments by index cell: (line, segment) pairs, flat, segment i running from point i.
var _line_index: Dictionary[Vector2i, PackedInt32Array] = {}
# Index cells that water (a water area's bounds, a stream within its half width) reaches.
var _wet_cells: Dictionary[Vector2i, bool] = {}


func _init(p_data: TerrainData, brushes: Dictionary[String, TerrainBrush]) -> void:
	data = p_data
	_brushes = brushes
	refresh()


## Rebuild the prepared features after [member data] changed (e.g. an engineer built a bridge).
func refresh() -> void:
	missing_brushes.clear()
	_areas.clear()
	_lines.clear()
	_area_index.clear()
	_line_index.clear()
	_wet_cells.clear()
	for i in data.surfaces.size():
		var area := _make_area(data.surfaces[i], i)
		if area:
			_areas.append(area)
			_index_area(area)
	for l in data.lines:
		var brush := find_brush(l.brush_id)
		if brush and l.points.size() >= 2:
			var line := Line.new()
			line.line = l
			line.brush = brush
			line.bounds = _bounds(l.points)
			_index_line(l.points, _lines.size())
			_lines.append(line)
			if brush.movement_multiplier(Mobility.Profile.WHEELED) <= 0.0:
				for j in l.points.size() - 1:  # each stretch, not the whole river's bounds
					_mark_wet(_bounds(l.points.slice(j, j + 2)).grow(STREAM_HALF_M))
	for area in _areas:
		if area.brush.movement_multiplier(Mobility.Profile.WHEELED) <= 0.0:
			_mark_wet_area(area)
	for pt in data.points:
		find_brush(pt.brush_id)


## Map size in metres.
func size_m() -> Vector2:
	return Vector2(data.width_m, data.height_m)


func contains(p_m: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size_m()).has_point(p_m)


## Ground height at [param p_m] in metres above sea level (nearest heightmap sample).
func elevation_m_at(p_m: Vector2) -> float:
	var img := data.elevation
	var base := float(data.base_elevation_m)
	if img == null or img.is_empty():
		return base
	var res := maxf(data.elevation_resolution_m, 1.0)
	var x := clampi(roundi(p_m.x / res), 0, img.get_width() - 1)
	var y := clampi(roundi(p_m.y / res), 0, img.get_height() - 1)
	return img.get_pixel(x, y).r + base


## The top-most area under [param p_m] (highest brush z, later surface on ties), or null.
func area_at(p_m: Vector2) -> Area:
	var best: Area = null
	for area: Area in _area_index.get(_cell(p_m), []):
		if not area.bounds.has_point(p_m):
			continue
		if not Geometry2D.is_point_in_polygon(p_m, area.polygon):
			continue
		if (
			best == null
			or area.brush.z_index > best.brush.z_index
			or (area.brush.z_index == best.brush.z_index and area.order > best.order)
		):
			best = area
	return best


## The brush of the top-most area under [param p_m], or null on open ground.
func area_brush_at(p_m: Vector2) -> TerrainBrush:
	var area := area_at(p_m)
	return area.brush if area else null


## Lines that pass within [param radius_m] of [param p_m].
func lines_near(p_m: Vector2, radius_m: float) -> Array[Line]:
	var hit: Dictionary[int, bool] = {}
	var lo := _cell(p_m - Vector2.ONE * radius_m)
	var hi := _cell(p_m + Vector2.ONE * radius_m)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var pairs: PackedInt32Array = _line_index.get(Vector2i(x, y), PackedInt32Array())
			for k in range(0, pairs.size(), 2):
				var i := pairs[k]
				if hit.has(i):
					continue
				var pts := _lines[i].line.points
				var j := pairs[k + 1]
				var q := Geometry2D.get_closest_point_to_segment(p_m, pts[j], pts[j + 1])
				if p_m.distance_to(q) <= radius_m:
					hit[i] = true
	var order := hit.keys()
	order.sort()  # in the map's order, as the simulation expects the same answer every run
	var out: Array[Line] = []
	for i: int in order:
		out.append(_lines[i])
	return out


## Where wheeled vehicles could not go but for a road: a water area, or near a stream line.
func is_water(p_m: Vector2) -> bool:
	var area := area_brush_at(p_m)
	if area and area.movement_multiplier(Mobility.Profile.WHEELED) <= 0.0:
		return true
	for line in lines_near(p_m, STREAM_HALF_M):
		if line.brush.movement_multiplier(Mobility.Profile.WHEELED) <= 0.0:
			return true
	return false


## The stretches of the polyline [param points] that cross water (a road's bridges), each as
## (from, to) in metres along it, reaching [constant CROSSING_PAD_M] onto both banks.
func water_crossings(points: PackedVector2Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var along := 0.0
	var start := -1.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var seg := a.distance_to(points[i])
		if not _touches_wet(a, points[i]):  # dry all along: what sampling would find, sooner
			if start >= 0.0:
				out.append(Vector2(start - CROSSING_PAD_M, along + CROSSING_PAD_M))
				start = -1.0
			along += seg
			continue
		var t := 0.0
		while t <= seg:
			var wet := is_water(a.lerp(points[i], t / seg if seg > 0.0 else 0.0))
			if wet and start < 0.0:
				start = along + t
			elif not wet and start >= 0.0:
				out.append(Vector2(start - CROSSING_PAD_M, along + t + CROSSING_PAD_M))
				start = -1.0
			t += WATER_STEP_M
		along += seg
	if start >= 0.0:
		out.append(Vector2(start - CROSSING_PAD_M, along))
	for i in out.size():
		out[i] = out[i].clamp(Vector2.ZERO, Vector2.ONE * along)
	return out


## The part of the polyline [param points] from [param from_m] to [param to_m] metres along it.
static func slice_polyline(
	points: PackedVector2Array, from_m: float, to_m: float
) -> PackedVector2Array:
	var out := PackedVector2Array()
	var along := 0.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var seg := a.distance_to(b)
		var lo := clampf((from_m - along) / seg, 0.0, 1.0) if seg > 0.0 else 0.0
		var hi := clampf((to_m - along) / seg, 0.0, 1.0) if seg > 0.0 else 0.0
		if hi > lo:
			if out.is_empty():
				out.append(a.lerp(b, lo))
			out.append(a.lerp(b, hi))
		along += seg
	return out


## Length of the polyline [param points].
static func polyline_length(points: PackedVector2Array) -> float:
	var length := 0.0
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	return length


## Every prepared area, in surface order.
func areas() -> Array[Area]:
	return _areas


## Every prepared line, in line order.
func lines() -> Array[Line]:
	return _lines


## Shortest distance from [param p] to the polyline [param points].
static func distance_to_polyline(p: Vector2, points: PackedVector2Array) -> float:
	var best := INF
	for i in range(1, points.size()):
		var q := Geometry2D.get_closest_point_to_segment(p, points[i - 1], points[i])
		best = minf(best, p.distance_to(q))
	return best


## The brush named [param id]; null (and listed in [member missing_brushes]) if unknown.
func find_brush(id: String) -> TerrainBrush:
	var brush: TerrainBrush = _brushes.get(id)
	if brush == null and not missing_brushes.has(id):
		missing_brushes.append(id)
	return brush


func _make_area(s: TerrainSurface, order: int) -> Area:
	var brush := find_brush(s.brush_id)
	var pts := s.points
	if s.closed and pts.size() >= 2 and pts[0].is_equal_approx(pts[pts.size() - 1]):
		pts = pts.slice(0, pts.size() - 1)
	if brush == null or pts.size() < 3:
		return null
	var area := Area.new()
	area.surface = s
	area.brush = brush
	area.polygon = pts
	area.bounds = _bounds(pts)
	area.order = order
	return area


func _index_area(area: Area) -> void:
	var lo := _cell(area.bounds.position)
	var hi := _cell(area.bounds.end)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, y)
			if not _area_index.has(key):
				_area_index[key] = []
			_area_index[key].append(area)


func _index_line(points: PackedVector2Array, line: int) -> void:
	for j in points.size() - 1:
		var lo := _cell(points[j].min(points[j + 1]))
		var hi := _cell(points[j].max(points[j + 1]))
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var key := Vector2i(x, y)
				var pairs: PackedInt32Array = _line_index.get(key, PackedInt32Array())
				pairs.append(line)
				pairs.append(j)
				_line_index[key] = pairs


func _mark_wet(rect: Rect2) -> void:
	var lo := _cell(rect.position)
	var hi := _cell(rect.end)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			_wet_cells[Vector2i(x, y)] = true


# Mark the cells along [param area]'s outline and those whose centres it covers (a long river's
# bounds would cover far more).
func _mark_wet_area(area: Area) -> void:
	var poly := area.polygon
	for k in poly.size():
		_mark_wet(_bounds(PackedVector2Array([poly[k], poly[(k + 1) % poly.size()]])))
	var lo := _cell(area.bounds.position)
	var hi := _cell(area.bounds.end)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, y)
			var mid := (Vector2(key) + Vector2(0.5, 0.5)) * INDEX_CELL_M
			if not _wet_cells.has(key) and Geometry2D.is_point_in_polygon(mid, poly):
				_wet_cells[key] = true


# Whether water reaches any index cell the segment from [param a] to [param b] spans.
func _touches_wet(a: Vector2, b: Vector2) -> bool:
	var lo := _cell(a.min(b))
	var hi := _cell(a.max(b))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			if _wet_cells.has(Vector2i(x, y)):
				return true
	return false


static func _cell(p_m: Vector2) -> Vector2i:
	return Vector2i(floori(p_m.x / INDEX_CELL_M), floori(p_m.y / INDEX_CELL_M))


static func _bounds(points: PackedVector2Array) -> Rect2:
	var r := Rect2(points[0], Vector2.ZERO)
	for p in points:
		r = r.expand(p)
	return r

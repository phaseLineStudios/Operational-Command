class_name TerrainModel
extends RefCounted
## Read-only queries over one map: heights and which terrain feature is where.
##
## Built from a [TerrainData] plus its brushes, so the domain never touches the
## content service. Features whose brush is unknown are left out and listed in
## [member missing_brushes]. Call [method refresh] after the terrain changes.

## Side of the spatial index cells, in metres.
const INDEX_CELL_M := 200.0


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
			_lines.append(line)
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
	var out: Array[Line] = []
	for line in _lines:
		if not line.bounds.grow(radius_m).has_point(p_m):
			continue
		if distance_to_polyline(p_m, line.line.points) <= radius_m:
			out.append(line)
	return out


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


static func _cell(p_m: Vector2) -> Vector2i:
	return Vector2i(floori(p_m.x / INDEX_CELL_M), floori(p_m.y / INDEX_CELL_M))


static func _bounds(points: PackedVector2Array) -> Rect2:
	var r := Rect2(points[0], Vector2.ZERO)
	for p in points:
		r = r.expand(p)
	return r

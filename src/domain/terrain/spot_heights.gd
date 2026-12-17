class_name SpotHeights
extends RefCounted
## Spot elevations a map prints by itself: on summits and at road junctions.

## A road that ends this close to another road joins it, in m.
const JOIN_M := 3.0


## Points kept apart: tells whether a new point comes within a distance (up to the cell size)
## of one already added, looking only at the cells round it.
class Spacing:
	extends RefCounted

	var _cell_m: float
	var _cells: Dictionary[Vector2i, PackedVector2Array] = {}

	func _init(cell_m: float) -> void:
		_cell_m = maxf(cell_m, 0.001)

	## Whether a point added so far lies closer than [param d_m] (at most the cell size) to
	## [param p].
	func near(p: Vector2, d_m: float) -> bool:
		var c := _key(p)
		for y in range(c.y - 1, c.y + 2):
			for x in range(c.x - 1, c.x + 2):
				var list: PackedVector2Array = _cells.get(Vector2i(x, y), PackedVector2Array())
				for q in list:
					if q.distance_to(p) < d_m:
						return true
		return false

	func add(p: Vector2) -> void:
		var c := _key(p)
		var list: PackedVector2Array = _cells.get(c, PackedVector2Array())
		list.append(p)
		_cells[c] = list

	func _key(p: Vector2) -> Vector2i:
		return Vector2i(floori(p.x / _cell_m), floori(p.y / _cell_m))


## Summits of [param data]'s heightmap, highest first, in metres: samples no lower than their
## eight neighbours that stand at least [param min_rise_m] above all the ground
## [param spacing_m] / 2 around them, no two closer than [param spacing_m]. High ground running
## off the map's edge is not a summit.
static func summits(data: TerrainData, spacing_m: float, min_rise_m: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var img := data.elevation
	if img == null or img.is_empty() or spacing_m <= 0.0:
		return out
	var w := img.get_width()
	var h := img.get_height()
	var z := img.get_data().to_float32_array()
	var res := maxf(data.elevation_resolution_m, 1.0)
	var reach := maxi(1, ceili(spacing_m * 0.5 / res))
	var found: Array[Vector3] = []  # x, y in samples, elevation
	var ring := PackedInt32Array()  # 16 samples on a circle of reach round a sample, as offsets
	for i in 16:
		var d := Vector2.RIGHT.rotated(TAU * i / 16.0) * reach
		ring.append(roundi(d.y) * w + roundi(d.x))
	for y in range(reach, h - reach):
		for x in range(reach, w - reach):
			var e := z[y * w + x]
			if z[y * w + x - 1] > e or z[y * w + x + 1] > e:  # on a slope: most samples
				continue
			if _is_top(z, w, x, y, e) and e - _ring_max(z, y * w + x, ring) >= min_rise_m:
				found.append(Vector3(x, y, e))
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z > b.z)
	var min_d := spacing_m / res
	var kept := Spacing.new(min_d)
	for f in found:
		var p := Vector2(f.x, f.y)
		if not kept.near(p, min_d):
			kept.add(p)
			out.append(p * res)
	return out


## Road junctions of [param terrain], in metres: where a road (a line whose brush has a
## [member TerrainBrush.road_bias] under 1) ends on another road. A junction where several roads
## end is listed once per road.
static func junctions(terrain: TerrainModel) -> PackedVector2Array:
	var out := PackedVector2Array()
	for line in terrain.lines():
		var pts := line.line.points
		if line.brush.road_bias >= 1.0 or pts.size() < 2:
			continue
		for end: Vector2 in [pts[0], pts[pts.size() - 1]]:
			for other in terrain.lines_near(end, JOIN_M):
				if other != line and other.brush.road_bias < 1.0:
					out.append(end)
					break
	return out


# Whether sample (x, y) of elevation e is no lower than its eight neighbours.
static func _is_top(z: PackedFloat32Array, w: int, x: int, y: int, e: float) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if z[(y + dy) * w + x + dx] > e:
				return false
	return true


# The highest of the samples at [param ring] offsets round sample [param at].
static func _ring_max(z: PackedFloat32Array, at: int, ring: PackedInt32Array) -> float:
	var top := -INF
	for o in ring:
		top = maxf(top, z[at + o])
	return top

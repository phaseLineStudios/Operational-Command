class_name SpotHeights
extends RefCounted
## Spot elevations a map prints by itself: on summits and at road junctions.

## A road that ends this close to another road joins it, in m.
const JOIN_M := 3.0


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
	for y in range(reach, h - reach):
		for x in range(reach, w - reach):
			var e := z[y * w + x]
			if _is_top(z, w, x, y, e) and e - _ring_max(z, w, x, y, reach) >= min_rise_m:
				found.append(Vector3(x, y, e))
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z > b.z)
	var min_d := spacing_m / res
	var kept: Array[Vector2] = []
	for f in found:
		var p := Vector2(f.x, f.y)
		if kept.all(func(k: Vector2) -> bool: return k.distance_to(p) >= min_d):
			kept.append(p)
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


# The highest of 16 samples on a ring [param r] samples round (x, y).
static func _ring_max(z: PackedFloat32Array, w: int, x: int, y: int, r: int) -> float:
	var top := -INF
	for i in 16:
		var d := Vector2.RIGHT.rotated(TAU * i / 16.0) * r
		top = maxf(top, z[(y + roundi(d.y)) * w + x + roundi(d.x)])
	return top

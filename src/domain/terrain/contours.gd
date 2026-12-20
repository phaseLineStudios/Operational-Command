class_name Contours
extends RefCounted
## Contour lines from a map's height samples (marching squares), smoothed for drawing.
##
## Lines are in metres and keyed by absolute elevation (base elevation included),
## at every [member TerrainData.contour_interval_m]. A line that closes on
## itself repeats its first point at the end.

## Default spacing the lines are resampled to before smoothing, in metres.
const RESAMPLE_M := 5.0
## Default rounds of Chaikin corner cutting.
const SMOOTH_ROUNDS := 1

# Marching-squares segments per corner case, as pairs of cell edges
# (0 top, 1 right, 2 bottom, 3 left). Saddles (5, 10) are resolved by the centre.
const _CASES := {
	1: [3, 0],
	14: [3, 0],
	2: [0, 1],
	13: [0, 1],
	4: [1, 2],
	11: [1, 2],
	8: [2, 3],
	7: [2, 3],
	3: [3, 1],
	12: [3, 1],
	6: [0, 2],
	9: [0, 2],
}


## Contour lines of [param terrain]: elevation (m) to its lines.
static func build(
	terrain: TerrainData, resample_m: float = RESAMPLE_M, smooth_rounds: int = SMOOTH_ROUNDS
) -> Dictionary[int, Array]:
	var out: Dictionary[int, Array] = {}
	var img := terrain.elevation
	if img == null or img.get_width() < 2 or img.get_height() < 2:
		return out
	var w := img.get_width()
	var h := img.get_height()
	var rf := img
	if rf.get_format() != Image.FORMAT_RF:
		rf = img.duplicate() as Image
		rf.convert(Image.FORMAT_RF)
	var z := rf.get_data().to_float32_array()
	var lo := INF
	var hi := -INF
	for v in z:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	var base := float(terrain.base_elevation_m)
	var step := float(maxi(1, terrain.contour_interval_m))
	var res := float(maxi(1, terrain.elevation_resolution_m))
	var first := floorf((lo + base) / step) * step
	var count := floori((hi + base + 0.0001 - first) / step) + 1
	var levels := PackedFloat32Array()
	for k in count:
		levels.append(first + k * step - base)
	var traced := _trace(z, w, h, res, levels, first - base, step)
	for k in count:
		var lines: Array[PackedVector2Array] = []
		for line: PackedVector2Array in traced[k]:
			lines.append(smooth(line, resample_m, smooth_rounds))
		if not lines.is_empty():
			out[roundi(first + k * step)] = lines
	return out


## [param line] resampled to points [param step_m] apart, then corner-cut
## [param rounds] times; open lines keep their end points.
static func smooth(line: PackedVector2Array, step_m: float, rounds: int) -> PackedVector2Array:
	var closed := line.size() > 2 and line[0].is_equal_approx(line[line.size() - 1])
	var out := _resample(line, maxf(0.5, step_m), closed) if step_m > 0.0 else line
	for i in rounds:
		out = _chaikin(out, closed)
	return out


# Polylines where the height crosses each of [param levels] (evenly [param step] apart from
# [param first]), joined across cells: one pass over the cells, each visiting only the levels
# between its lowest and highest corner.
static func _trace(
	z: PackedFloat32Array,
	w: int,
	h: int,
	res: float,
	levels: PackedFloat32Array,
	first: float,
	step: float
) -> Array[Array]:
	var points: Array[Dictionary] = []
	var links: Array[Dictionary] = []
	for k in levels.size():
		var p: Dictionary[int, Vector2] = {}
		var l: Dictionary[int, PackedInt32Array] = {}
		points.append(p)
		links.append(l)
	for j in h - 1:
		for i in w - 1:
			var tl := z[j * w + i]
			var tr := z[j * w + i + 1]
			var br := z[(j + 1) * w + i + 1]
			var bl := z[(j + 1) * w + i]
			var mn := minf(minf(tl, tr), minf(br, bl))
			var mx := maxf(maxf(tl, tr), maxf(br, bl))
			if mx - mn <= 0.0:
				continue
			var k := maxi(0, floori((mn - first) / step))
			while k < levels.size() and levels[k] < mx:
				var level := levels[k]
				k += 1
				var c := (
					(1 if tl > level else 0)
					| (2 if tr > level else 0)
					| (4 if br > level else 0)
					| (8 if bl > level else 0)
				)
				if c == 0 or c == 15:
					continue
				var pts: Dictionary[int, Vector2] = points[k - 1]
				var lks: Dictionary[int, PackedInt32Array] = links[k - 1]
				# Edge ids are shared with the neighbouring cell, so lines join exactly.
				var edges := PackedInt32Array(
					[_h_edge(i, j, w), _v_edge(i + 1, j, w), _h_edge(i, j + 1, w), _v_edge(i, j, w)]
				)
				var pairs: Array = []
				if c == 5 or c == 10:
					var centre_high := (tl + tr + br + bl) * 0.25 > level
					if centre_high == (c == 5):
						pairs = [[0, 1], [2, 3]]
					else:
						pairs = [[3, 0], [1, 2]]
				else:
					pairs = [_CASES[c]]
				for pair: Array in pairs:
					var a: int = edges[pair[0]]
					var b: int = edges[pair[1]]
					for e: int in [a, b]:
						if not pts.has(e):
							pts[e] = _edge_point(e, w, z, res, level)
					_link(lks, a, b)
					_link(lks, b, a)
	var out: Array[Array] = []
	for k in levels.size():
		out.append(_chains(points[k], links[k]))
	return out


static func _h_edge(i: int, j: int, w: int) -> int:
	return (j * w + i) * 2


static func _v_edge(i: int, j: int, w: int) -> int:
	return (j * w + i) * 2 + 1


static func _edge_point(e: int, w: int, z: PackedFloat32Array, res: float, level: float) -> Vector2:
	@warning_ignore("integer_division")
	var cell := e / 2
	var i := cell % w
	@warning_ignore("integer_division")
	var j := cell / w
	var other := cell + (1 if e % 2 == 0 else w)
	var a := z[cell]
	var d := z[other] - a
	var t := 0.5 if absf(d) < 1e-6 else clampf((level - a) / d, 0.0, 1.0)
	if e % 2 == 0:
		return Vector2((i + t) * res, j * res)
	return Vector2(i * res, (j + t) * res)


static func _link(links: Dictionary[int, PackedInt32Array], a: int, b: int) -> void:
	if not links.has(a):
		links[a] = PackedInt32Array()
	links[a].append(b)


# Walk the edge graph into polylines: open chains from their ends first, then loops.
static func _chains(
	points: Dictionary[int, Vector2], links: Dictionary[int, PackedInt32Array]
) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var used: Dictionary[int, bool] = {}
	var starts: Array[int] = []
	for e in links:
		if links[e].size() == 1:
			starts.append(e)
	starts.append_array(links.keys())
	for start in starts:
		if used.has(start):
			continue
		var line := PackedVector2Array([points[start]])
		used[start] = true
		var cur := start
		while true:
			var next := -1
			for n in links[cur]:
				if not used.has(n):
					next = n
					break
			if next == -1:
				if links[cur].has(start) and line.size() > 2:
					line.append(points[start])
				break
			used[next] = true
			line.append(points[next])
			cur = next
		if line.size() >= 2:
			out.append(line)
	return out


static func _resample(line: PackedVector2Array, step: float, closed: bool) -> PackedVector2Array:
	var total := 0.0
	for i in range(1, line.size()):
		total += line[i - 1].distance_to(line[i])
	if total <= step:
		return line
	var out := PackedVector2Array([line[0]])
	var target := step
	var walked := 0.0
	for i in range(1, line.size()):
		var a := line[i - 1]
		var seg := a.distance_to(line[i])
		while seg > 0.0 and target <= walked + seg:
			out.append(a.lerp(line[i], (target - walked) / seg))
			target += step
		walked += seg
	var last := line[line.size() - 1]
	if not out[out.size() - 1].is_equal_approx(last):
		out.append(line[0] if closed else last)
	return out


static func _chaikin(line: PackedVector2Array, closed: bool) -> PackedVector2Array:
	var n := line.size()
	if n < 3:
		return line
	var out := PackedVector2Array()
	if closed:
		# The last point repeats the first; cut every corner of the loop.
		for i in n - 1:
			var p := line[i]
			var q := line[i + 1]
			out.append(p.lerp(q, 0.25))
			out.append(p.lerp(q, 0.75))
		out.append(out[0])
		return out
	out.append(line[0])
	for i in n - 1:
		var p := line[i]
		var q := line[i + 1]
		if i > 0:
			out.append(p.lerp(q, 0.25))
		if i < n - 2:
			out.append(p.lerp(q, 0.75))
	out.append(line[n - 1])
	return out

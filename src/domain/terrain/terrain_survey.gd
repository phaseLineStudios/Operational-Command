class_name TerrainSurvey
extends RefCounted
## What lies in each cell of a grid laid over a map, worked out once for every [PathGrid] on it:
## the grade, the top area and the lines that pass near, all at the cell's centre. Built in
## sweeps (areas row by row, lines along their length) rather than a lookup per cell, so large
## maps survey in a fraction of the time.

## Side of a cell, in metres.
var cell_m: float
var cols: int
var rows: int
## Rise over run at each cell (row by row).
var grade: PackedFloat32Array
## The top area at each cell as an index into [method TerrainModel.areas]; -1 for open ground.
var area: PackedInt32Array
## Cell (y * cols + x) to the lines within the line radius of its centre, as indices into
## [method TerrainModel.lines] in the map's order; cells near no line are missing.
var lines: Dictionary[int, PackedInt32Array] = {}


func _init(model: TerrainModel, p_cell_m: float, line_radius_m: float) -> void:
	cell_m = p_cell_m
	cols = ceili(model.data.width_m / cell_m)
	rows = ceili(model.data.height_m / cell_m)
	_survey_grade(model)
	_survey_areas(model)
	_survey_lines(model, line_radius_m)


## Survey the lines again after they changed (a bridge built or blown); areas and heights stay.
func resurvey_lines(model: TerrainModel, line_radius_m: float) -> void:
	lines.clear()
	_survey_lines(model, line_radius_m)


## Centre of cell ([param x], [param y]) in metres.
func centre(x: int, y: int) -> Vector2:
	return (Vector2(x, y) + Vector2(0.5, 0.5)) * cell_m


# Grade from the heights half a cell either side of the centre (as TerrainModel reads them).
func _survey_grade(model: TerrainModel) -> void:
	grade.resize(cols * rows)
	var img := model.data.elevation
	if img == null or img.is_empty():
		return  # flat
	var heights := img.get_data().to_float32_array()
	var w := img.get_width()
	var h := img.get_height()
	var res := maxf(model.data.elevation_resolution_m, 1.0)
	# the sample columns and rows half a cell either side of each centre, worked out once
	var left := PackedInt32Array()
	var right := PackedInt32Array()
	var mid_x := PackedInt32Array()
	for x in cols:
		var cx := (x + 0.5) * cell_m
		left.append(clampi(roundi((cx - cell_m * 0.5) / res), 0, w - 1))
		right.append(clampi(roundi((cx + cell_m * 0.5) / res), 0, w - 1))
		mid_x.append(clampi(roundi(cx / res), 0, w - 1))
	for y in rows:
		var cy := (y + 0.5) * cell_m
		var up := clampi(roundi((cy - cell_m * 0.5) / res), 0, h - 1) * w
		var down := clampi(roundi((cy + cell_m * 0.5) / res), 0, h - 1) * w
		var mid := clampi(roundi(cy / res), 0, h - 1) * w
		for x in cols:
			var dx := heights[mid + right[x]] - heights[mid + left[x]]
			var dy := heights[down + mid_x[x]] - heights[up + mid_x[x]]
			grade[y * cols + x] = Vector2(dx, dy).length() / cell_m


# Each area fills the cells whose centres it covers, row by row; a higher z, or a later area of
# the same z, wins (as TerrainModel.area_at picks).
func _survey_areas(model: TerrainModel) -> void:
	area.resize(cols * rows)
	area.fill(-1)
	var areas := model.areas()
	var half := cell_m * 0.5
	for i in areas.size():
		var a := areas[i]
		var z := a.brush.z_index
		var poly := a.polygon
		var y0 := maxi(ceili((a.bounds.position.y - half) / cell_m), 0)
		var y1 := mini(floori((a.bounds.end.y - half) / cell_m), rows - 1)
		for y in range(y0, y1 + 1):
			var cy := y * cell_m + half
			var xs := PackedFloat32Array()
			for k in poly.size():
				var p := poly[k]
				var q := poly[(k + 1) % poly.size()]
				if (p.y > cy) != (q.y > cy):
					xs.append(p.x + (cy - p.y) * (q.x - p.x) / (q.y - p.y))
			xs.sort()
			for k in range(0, xs.size() - 1, 2):
				var x0 := maxi(ceili((xs[k] - half) / cell_m), 0)
				var x1 := mini(ceili((xs[k + 1] - half) / cell_m) - 1, cols - 1)
				for x in range(x0, x1 + 1):
					var c := y * cols + x
					if area[c] < 0 or z >= areas[area[c]].brush.z_index:
						area[c] = i


# Each line marks the cells whose centres lie within [param radius_m] of it.
func _survey_lines(model: TerrainModel, radius_m: float) -> void:
	var all := model.lines()
	var half := cell_m * 0.5
	for i in all.size():
		var pts := all[i].line.points
		for j in pts.size() - 1:
			var a := pts[j]
			var b := pts[j + 1]
			var lo := a.min(b) - Vector2.ONE * radius_m
			var hi := a.max(b) + Vector2.ONE * radius_m
			for y in range(
				maxi(ceili((lo.y - half) / cell_m), 0),
				mini(floori((hi.y - half) / cell_m), rows - 1) + 1
			):
				for x in range(
					maxi(ceili((lo.x - half) / cell_m), 0),
					mini(floori((hi.x - half) / cell_m), cols - 1) + 1
				):
					var p := centre(x, y)
					if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) > radius_m:
						continue
					var c := y * cols + x
					var near: PackedInt32Array = lines.get(c, PackedInt32Array())
					if near.is_empty() or near[-1] != i:
						near.append(i)
						lines[c] = near

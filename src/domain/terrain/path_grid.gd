class_name PathGrid
extends RefCounted
## Movement costs for one mobility profile over a map, and A* paths across it.
##
## The map is cut into [constant CELL_M] cells. Each cell costs the movement
## multiplier of what covers it, times a slope penalty, times a road
## preference. Cells are blocked when their area or a line has cost 0 (water,
## creeks) unless a bridge or road crosses there, or when the slope is too steep.

## How a route is chosen: [constant ROADS] prefers roads, [constant SHORTEST] goes by
## terrain cost alone, [constant COVER] keeps to woods and towns and avoids open ground.
## The costs of [constant SHORTEST] are the true terrain costs (used for speed).
enum Route { ROADS, SHORTEST, COVER }

## Side of a cell, in metres.
const CELL_M := 25.0
## Cost added per unit of grade (rise over run): cost *= 1 + SLOPE_COST * grade.
const SLOPE_COST := 2.0
## Grade at and above which a cell is impassable.
const MAX_GRADE := 1.2
## [constant Route.COVER]: cost multiplier of fully open ground; it falls to 1 at
## [constant COVER_FULL] concealment.
const OPEN_GROUND_COST := 4.0
## Concealment at which ground counts as full cover for [constant Route.COVER].
const COVER_FULL := 0.5
## Distance within which a line (road, creek, bridge) affects a cell, in metres.
const LINE_RADIUS_M := 17.0
## Lowest road preference a road brush can give.
const MIN_ROAD_BIAS := 0.05
## How far (in cells) a blocked start or goal is moved to reach passable ground.
const SNAP_CELLS := 8

## Mobility profile the costs are for.
var profile: Mobility.Profile
## How the routes on this grid are chosen.
var route: Route
var cols: int
var rows: int

var _astar := AStarGrid2D.new()


## Costs for [param p_profile] and [param p_route] on [param model]; pass a [param survey] of it
## (cell [constant CELL_M], radius [constant LINE_RADIUS_M]) to share one between grids.
func _init(
	model: TerrainModel,
	p_profile: Mobility.Profile,
	p_route := Route.ROADS,
	survey: TerrainSurvey = null
) -> void:
	profile = p_profile
	route = p_route
	if survey == null:
		survey = TerrainSurvey.new(model, CELL_M, LINE_RADIUS_M)
	cols = survey.cols
	rows = survey.rows
	_astar.region = Rect2i(0, 0, cols, rows)
	_astar.cell_size = Vector2(CELL_M, CELL_M)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.update()
	_paint(model, survey, Rect2i(0, 0, cols, rows))


## Work out the costs of the cells touching [param area_m] again from [param survey] (already
## updated) after the map changed there, e.g. a bridge built or blown.
func repaint(model: TerrainModel, survey: TerrainSurvey, area_m: Rect2) -> void:
	var lo := cell_at(area_m.position)
	_paint(model, survey, Rect2i(lo, cell_at(area_m.end) - lo + Vector2i.ONE))


func _paint(model: TerrainModel, survey: TerrainSurvey, cells: Rect2i) -> void:
	var areas := model.areas()
	var lines := model.lines()
	var none := PackedInt32Array()
	# cost of each area (and open ground, last) with no line near: most cells, worked out once
	var plain := PackedFloat64Array()
	for a in areas:
		plain.append(_ground_cost(a.brush, none, lines))
	plain.append(_ground_cost(null, none, lines))
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var c := y * cols + x
			var a := survey.area[c]
			var near: PackedInt32Array = survey.lines.get(c, none)
			var ground: float
			if near.is_empty():
				ground = plain[a if a >= 0 else areas.size()]
			else:
				ground = _ground_cost(areas[a].brush if a >= 0 else null, near, lines)
			var grade := survey.grade[c]
			var cost := INF
			if grade < MAX_GRADE and not is_inf(ground):  # impassable stays so, not capped
				cost = clampf(ground * (1.0 + SLOPE_COST * grade), 0.001, 1e4)
			_astar.set_point_solid(Vector2i(x, y), is_inf(cost))
			if not is_inf(cost):
				_astar.set_point_weight_scale(Vector2i(x, y), cost)


## Path from [param from_m] to [param to_m] as cell centres in metres; empty when unreachable.
## Points outside the map are clamped to its edge; a start or goal on blocked ground (a
## creek bank, a cliff) moves to the nearest passable cell within [constant SNAP_CELLS].
func find_path_m(from_m: Vector2, to_m: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var from := _passable_near(cell_at(from_m))
	var to := _passable_near(cell_at(to_m))
	if _astar.is_point_solid(from) or _astar.is_point_solid(to):
		return out
	for c in _astar.get_id_path(from, to):
		out.append(cell_center_m(c))
	return out


## Seconds to follow [param path_m] at [param speed_mps] on open ground; INF when it crosses a
## blocked cell.
func travel_time_s(path_m: PackedVector2Array, speed_mps: float) -> float:
	if path_m.size() < 2 or speed_mps <= 0.0:
		return 0.0
	var t := 0.0
	for i in range(1, path_m.size()):
		var a := path_m[i - 1]
		var b := path_m[i]
		# Sample about once per cell, so a long straight leg sees what it crosses.
		var steps := maxi(1, ceili(a.distance_to(b) / CELL_M))
		var step_m := a.distance_to(b) / steps
		for k in steps:
			var cost := cost_at(a.lerp(b, (k + 0.5) / steps))
			if is_inf(cost):
				return INF
			t += step_m * cost / speed_mps
	return t


## Cost multiplier of the cell under [param p_m]; INF when blocked.
func cost_at(p_m: Vector2) -> float:
	var c := cell_at(p_m)
	return INF if _astar.is_point_solid(c) else _astar.get_point_weight_scale(c)


func is_blocked(p_m: Vector2) -> bool:
	return _astar.is_point_solid(cell_at(p_m))


## The cell containing [param p_m], clamped to the map.
func cell_at(p_m: Vector2) -> Vector2i:
	return Vector2i(
		clampi(floori(p_m.x / CELL_M), 0, cols - 1), clampi(floori(p_m.y / CELL_M), 0, rows - 1)
	)


func cell_center_m(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL_M


## Make passable cells within [param radius_m] of [param centre_m] [param factor] times as costly
## to path through (e.g. a side's own minefield); only the cells touching [param clip_m] if it
## has an area.
func scale_cost_in_circle(
	centre_m: Vector2, radius_m: float, factor: float, clip_m := Rect2()
) -> void:
	var lo := cell_at(centre_m - Vector2(radius_m, radius_m))
	var hi := cell_at(centre_m + Vector2(radius_m, radius_m))
	if clip_m.has_area():
		lo = lo.max(cell_at(clip_m.position))
		hi = hi.min(cell_at(clip_m.end))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := Vector2i(x, y)
			if _astar.is_point_solid(c) or cell_center_m(c).distance_to(centre_m) > radius_m:
				continue
			_astar.set_point_weight_scale(c, _astar.get_point_weight_scale(c) * factor)


# [param c], or the nearest passable cell within SNAP_CELLS rings (c itself if none).
func _passable_near(c: Vector2i) -> Vector2i:
	if not _astar.is_point_solid(c):
		return c
	for r in range(1, SNAP_CELLS + 1):
		var best := c
		var best_d := INF
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				var n := Vector2i(x, y)
				if maxi(absi(x - c.x), absi(y - c.y)) != r or not _astar.is_in_boundsv(n):
					continue
				var d := Vector2(n - c).length_squared()
				if d < best_d and not _astar.is_point_solid(n):
					best = n
					best_d = d
		if best != c:
			return best
	return c


# The cost of a cell with [param grade], under [param area_brush] (null: open ground), near
# the [param lines] listed in [param near].
# A cell's cost before its slope: its area (null: open ground) and the lines near it.
func _ground_cost(
	area_brush: TerrainBrush, near: PackedInt32Array, lines: Array[TerrainModel.Line]
) -> float:
	var area := maxf(area_brush.movement_multiplier(profile), 0.0) if area_brush else 1.0
	var concealment := area_brush.concealment if area_brush else 0.0
	var line_cost := INF
	var line_blocks := false
	var on_bridge := false
	var road_bias := 1.0
	for i in near:
		var line := lines[i]
		var m := line.brush.movement_multiplier(profile)
		if m <= 0.0:
			line_blocks = true
			continue
		line_cost = minf(line_cost, m)
		road_bias = minf(road_bias, maxf(MIN_ROAD_BIAS, line.brush.road_bias))
		if line.brush.bridge_capacity_tons > 0.0:
			on_bridge = true
	on_bridge = on_bridge and profile != Mobility.Profile.RIVERINE

	var cost: float
	if on_bridge:
		cost = line_cost
	elif area <= 0.0 or line_blocks:
		return INF
	else:
		cost = minf(area, line_cost)
	if route == Route.ROADS:
		cost *= road_bias
	elif route == Route.COVER:
		cost *= lerpf(OPEN_GROUND_COST, 1.0, clampf(concealment / COVER_FULL, 0.0, 1.0))
	return cost

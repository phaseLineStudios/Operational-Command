class_name EngineerSystem
extends SimSystem
## Engineer tasks and minefields. An engineer works once it stands at the task site; when done
## it lays or clears a minefield, blows the bridges there (a road's only over the water), or
## bridges the nearest water. Enemy
## units driving through a minefield risk a mine strike, which shows their side the field;
## engineers spot enemy minefields they can see within [constant SPOT_M].

## Seconds of work on site per task.
const MINE_S := 30.0
const DEMOLITION_S := 20.0
const BRIDGE_S := 60.0
const CLEAR_S := 60.0
## The engineer must be within this distance of the site to work.
const ON_SITE_M := 30.0
## Radius of a laid minefield.
const MINEFIELD_RADIUS_M := 50.0
## How far past a minefield's edge an engineer sees it.
const SPOT_M := 300.0
## A clearing engineer works this far outside the field's edge.
const CLEAR_STANDOFF_M := 10.0
## Bridges within this distance of a demolition are destroyed.
const DEMOLITION_RADIUS_M := 60.0
## How far from the site to look for water to bridge, and the longest span.
const BRIDGE_SEARCH_M := 150.0
const MAX_SPAN_M := 300.0
## Bridge length added on each bank, and half the length across a creek.
const BRIDGE_OVERHANG_M := 15.0
const CREEK_HALF_SPAN_M := 20.0
## Brush id of built bridges.
const BRIDGE_BRUSH := "bridge"
## Chance of a mine strike per this many metres driven through an enemy minefield.
const MINE_STRIKE_EVERY_M := 25.0
const MINE_STRIKE_CHANCE := 0.15
## Casualties of a mine strike on a unit on foot (min, max); see [method VehicleDamage.mine].
const MINE_CASUALTIES := Vector2i(1, 3)

## Tasks accepted and not finished.
var tasks: Array[EngineerTask] = []


## Accept a [param kind] task for [param u] at [param target_m], using one of its engineer
## stores; replaces the unit's unfinished task. False when it has no stores of that kind.
func request(world: SimWorld, u: SimUnit, kind: EngineerTask.Kind, target_m: Vector2) -> bool:
	if not EngineerTask.has_stores(u, kind):
		return false
	if kind != EngineerTask.Kind.CLEAR:
		SupplySystem.change_ammo(world, u, EngineerTask.ammo_for(kind), -1)
	tasks = tasks.filter(func(t: EngineerTask) -> bool: return t.unit != u)
	var task := EngineerTask.new()
	task.unit = u
	task.kind = kind
	task.target_m = target_m
	task.duration_s = duration_s(kind)
	tasks.append(task)
	world.events.engineer_task_confirmed.emit(task)
	return true


func tick(world: SimWorld, dt: float) -> void:
	for task: EngineerTask in tasks.duplicate():
		var u := task.unit
		if not u.is_active():
			tasks.erase(task)
			continue
		if not _on_site(u, task):
			continue
		if not task.started:
			task.started = true
			world.events.engineer_task_started.emit(task)
		task.worked_s += dt
		if task.worked_s >= task.duration_s:
			tasks.erase(task)
			_complete(world, task)
	_mine_strikes(world)
	_spot_minefields(world)


## [param u] can work on [param task]: standing near the site, or arrived as close as the
## ground allows (a bridge site is in the water, so the path ends on the bank).
static func _on_site(u: SimUnit, task: EngineerTask) -> bool:
	if u.is_moving():
		return false
	if u.position_m.distance_to(task.target_m) <= ON_SITE_M:
		return true
	return u.mover.state == UnitMover.State.ARRIVED and u.mover.destination_m == task.target_m


## Seconds of work on site a [param kind] task takes.
static func duration_s(kind: EngineerTask.Kind) -> float:
	match kind:
		EngineerTask.Kind.MINE:
			return MINE_S
		EngineerTask.Kind.DEMOLITION:
			return DEMOLITION_S
		EngineerTask.Kind.CLEAR:
			return CLEAR_S
	return BRIDGE_S


## Where [param u] stands to clear the minefield at [param target_m]: just outside the edge of
## the known field there, on [param u]'s side; [param target_m] if it knows of none.
static func clearing_site(world: SimWorld, u: SimUnit, target_m: Vector2) -> Vector2:
	var fields := _known_fields_at(world, u.side, target_m, 0.0)
	if fields.is_empty():
		return target_m
	var z := fields[0]
	var away := (u.position_m - z.centre_m).normalized()
	if away.is_zero_approx():
		away = Vector2.DOWN
	return z.centre_m + away * (z.radius_m + CLEAR_STANDOFF_M)


# Minefields [param side] knows of whose edge is within [param margin_m] of [param p].
static func _known_fields_at(
	world: SimWorld, side: Stance.Side, p: Vector2, margin_m: float
) -> Array[SimZone]:
	var out: Array[SimZone] = []
	for z in world.zones_of(SimZone.Kind.MINEFIELD):
		if z.known_to(side) and p.distance_to(z.centre_m) <= z.radius_m + margin_m:
			out.append(z)
	return out


## Where a bridge built near [param target_m] would go: across the nearest creek or water area
## within [constant BRIDGE_SEARCH_M]; empty when there is none.
static func bridge_span(world: SimWorld, target_m: Vector2) -> PackedVector2Array:
	var best_d := BRIDGE_SEARCH_M
	var span := PackedVector2Array()
	for line in world.terrain.lines_near(target_m, BRIDGE_SEARCH_M):
		if line.brush.movement_multiplier(Mobility.Profile.WHEELED) > 0.0:
			continue
		var pts := line.line.points
		for i in range(1, pts.size()):
			var q := Geometry2D.get_closest_point_to_segment(target_m, pts[i - 1], pts[i])
			if q.distance_to(target_m) <= best_d:
				best_d = q.distance_to(target_m)
				var n := (pts[i] - pts[i - 1]).normalized().orthogonal() * CREEK_HALF_SPAN_M
				span = PackedVector2Array([q - n, q + n])
	for area in world.terrain.areas():
		if area.brush.movement_multiplier(Mobility.Profile.WHEELED) > 0.0:
			continue
		if not area.bounds.grow(best_d).has_point(target_m):
			continue
		var cross := _across_area(area.polygon, target_m)
		if cross.size() == 2 and cross[0].distance_to(target_m) <= best_d:
			best_d = cross[0].distance_to(target_m)
			span = cross
	return span


func _complete(world: SimWorld, task: EngineerTask) -> void:
	match task.kind:
		EngineerTask.Kind.MINE:
			world.add_zone(
				SimZone.new(
					SimZone.Kind.MINEFIELD, task.target_m, MINEFIELD_RADIUS_M, task.unit.side, INF
				)
			)
			world.paths.invalidate()
			world.events.minefield_changed.emit(world.zones[-1])
			task.succeeded = true
		EngineerTask.Kind.CLEAR:
			var margin := CLEAR_STANDOFF_M + ON_SITE_M
			for z in _known_fields_at(world, task.unit.side, task.target_m, margin):
				world.zones.erase(z)
				world.events.minefield_changed.emit(z)
				task.succeeded = true
			world.paths.invalidate()
		EngineerTask.Kind.DEMOLITION:
			task.succeeded = _demolish_near(world, task.target_m)
		EngineerTask.Kind.BRIDGE:
			var span := bridge_span(world, task.target_m)
			if span.size() == 2:
				var bridge := TerrainLine.new()
				bridge.id = _next_line_id(world)
				bridge.brush_id = BRIDGE_BRUSH
				bridge.points = span
				world.terrain_data.lines.append(bridge)
				task.succeeded = true
	if task.succeeded and task.kind == EngineerTask.Kind.BRIDGE:
		world.terrain_changed(_around(world.terrain_data.lines[-1].points))
	world.events.engineer_task_completed.emit(task)


## Destroy the bridges within [constant DEMOLITION_RADIUS_M] of [param target_m] (a scenario's
## blown bridge, or engineers' demolition); false if there was none.
static func destroy_bridges(world: SimWorld, target_m: Vector2) -> bool:
	return _demolish_near(world, target_m)


static func _demolish_near(world: SimWorld, target_m: Vector2) -> bool:
	var any := false
	var area := Rect2(target_m, Vector2.ZERO)
	for line in world.terrain.lines_near(target_m, DEMOLITION_RADIUS_M):
		if line.brush.bridge_capacity_tons > 0.0:
			var gone := _demolish(world, line.line, target_m)
			if not gone.is_empty():
				any = true
				area = area.merge(_around(gone))
	if any:
		world.terrain_changed(area)
	return any


# The cells [param points] could touch: their bounds grown by a line's reach.
static func _around(points: PackedVector2Array) -> Rect2:
	var r := Rect2(points[0], Vector2.ZERO)
	for p in points:
		r = r.expand(p)
	return r.grow(PathGrid.LINE_RADIUS_M + PathGrid.CELL_M)


## Blow the bridge of [param line] near [param target_m]: a built bridge goes whole; a road loses
## only its stretch over the water there, the rest staying as two roads. Returns the points
## that went (empty if nothing did).
static func _demolish(world: SimWorld, line: TerrainLine, target_m: Vector2) -> PackedVector2Array:
	if line.brush_id == BRIDGE_BRUSH:
		world.terrain_data.lines.erase(line)
		return line.points
	for span in world.terrain.water_crossings(line.points):
		var mid := TerrainModel.slice_polyline(line.points, span.x, span.y)
		if TerrainModel.distance_to_polyline(target_m, mid) > DEMOLITION_RADIUS_M:
			continue
		var after := TerrainModel.slice_polyline(
			line.points, span.y, TerrainModel.polyline_length(line.points)
		)
		line.points = TerrainModel.slice_polyline(line.points, 0.0, span.x)
		if line.points.size() < 2:
			world.terrain_data.lines.erase(line)
		if after.size() >= 2:
			var rest := TerrainLine.new()
			rest.id = _next_line_id(world)
			rest.brush_id = line.brush_id
			rest.width_px = line.width_px
			rest.points = after
			world.terrain_data.lines.append(rest)
		return mid
	return PackedVector2Array()


func _mine_strikes(world: SimWorld) -> void:
	var fields := world.zones_of(SimZone.Kind.MINEFIELD)
	if fields.is_empty():
		return
	for u in world.units:
		if not u.is_active() or u.moved_m <= 0.0:
			continue
		for z: SimZone in fields:
			if z.side == u.side or not z.contains(u.position_m):
				continue
			var chance := 1.0 - pow(1.0 - MINE_STRIKE_CHANCE, u.moved_m / MINE_STRIKE_EVERY_M)
			if world.rng.randf() < chance:
				if u.is_vehicle():
					VehicleDamage.mine(world, u)
				else:
					var n := world.rng.randi_range(MINE_CASUALTIES.x, MINE_CASUALTIES.y)
					Casualties.apply(world, u, n, SimEvents.Cause.MINE)
				_spotted(world, z, u.side)


func _spot_minefields(world: SimWorld) -> void:
	var fields := world.zones_of(SimZone.Kind.MINEFIELD)
	for u in world.units:
		if not u.is_active() or not u.is_engineer():
			continue
		for z: SimZone in fields:
			if z.known_to(u.side) or u.position_m.distance_to(z.centre_m) > z.radius_m + SPOT_M:
				continue
			if world.los.trace(u.position_m, z.centre_m) < LineOfSight.ATTEN_BLOCKS:
				_spotted(world, z, u.side)


static func _spotted(world: SimWorld, z: SimZone, side: Stance.Side) -> void:
	if z.spot(side):
		world.paths.invalidate()
		world.events.minefield_changed.emit(z)


# The way across [param polygon] from its edge nearest [param target_m], banks included.
static func _across_area(polygon: PackedVector2Array, target_m: Vector2) -> PackedVector2Array:
	var q := Vector2.INF
	var edge := Vector2.ZERO
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		var c := Geometry2D.get_closest_point_to_segment(target_m, a, b)
		if c.distance_to(target_m) < q.distance_to(target_m):
			q = c
			edge = b - a
	var inside := Geometry2D.is_point_in_polygon(target_m, polygon)
	var dir := (target_m - q) if inside else (q - target_m)
	if dir.length() < 0.5:
		dir = edge.orthogonal()
		if not Geometry2D.is_point_in_polygon(q + dir.normalized() * 2.0, polygon):
			dir = -dir
	dir = dir.normalized()
	var d := 1.0
	while d <= MAX_SPAN_M:
		var p := q + dir * d
		if not Geometry2D.is_point_in_polygon(p, polygon):
			return PackedVector2Array([q - dir * BRIDGE_OVERHANG_M, p + dir * BRIDGE_OVERHANG_M])
		d += 5.0
	return PackedVector2Array()


static func _next_line_id(world: SimWorld) -> int:
	var top := 0
	for l in world.terrain_data.lines:
		top = maxi(top, l.id)
	return top + 1

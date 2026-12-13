class_name Ground
extends RefCounted
## Picks good ground near a point: passable, concealing, and if asked able to see a point.

## Rings (as a share of the search radius) and points per ring that are tried.
const RINGS: Array[float] = [0.0, 0.5, 1.0]
const PER_RING := 8


## The best spot for [param u] within [param radius_m] of [param anchor]. Concealment counts
## most; seeing [param look_at] (INF: nothing to watch) counts next; staying near the anchor
## breaks ties. Falls back to [param anchor] if nothing nearby is passable.
static func best(
	world: SimWorld, u: SimUnit, anchor: Vector2, radius_m: float, look_at := Vector2.INF
) -> Vector2:
	var grid := world.paths.grid_for(u, PathGrid.Route.SHORTEST)
	var best_spot := anchor
	var best_score := -INF
	for ring in RINGS:
		var points := 1 if ring == 0.0 else PER_RING
		for i in points:
			var p := anchor + Vector2.from_angle(TAU * i / points) * radius_m * ring
			if not world.terrain.contains(p) or grid.is_blocked(p):
				continue
			var score := 2.0 * Ground.concealment(world, p) - 0.3 * ring
			if look_at.is_finite() and world.los.trace(p, look_at) < LineOfSight.ATTEN_BLOCKS:
				score += 1.0
			if score > best_score:
				best_score = score
				best_spot = p
	return best_spot


## A point [param distance_m] out from [param objective], swung 70 degrees to either side of
## the direction [param back] the attack comes from: the side that conceals more, on the map.
static func flank(world: SimWorld, objective: Vector2, back: Vector2, distance_m: float) -> Vector2:
	var left := objective + back.rotated(deg_to_rad(70.0)) * distance_m
	var right := objective + back.rotated(deg_to_rad(-70.0)) * distance_m
	if not world.terrain.contains(left):
		return right
	if not world.terrain.contains(right):
		return left
	return left if Ground.concealment(world, left) >= Ground.concealment(world, right) else right


## How well the ground at [param p] hides a unit, 0–1.
static func concealment(world: SimWorld, p: Vector2) -> float:
	var brush := world.terrain.area_brush_at(p)
	return clampf(brush.concealment, 0.0, 1.0) if brush else 0.0

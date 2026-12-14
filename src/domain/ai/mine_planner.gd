class_name MinePlanner
extends RefCounted
## A defending commander's engineers mine the approaches: each engineer that may leave its spot,
## has mine stores and sees no enemy close lays a field on the nearest road ahead of its spot
## (toward the nearest known enemy), or on the ground ahead when there is no road; never next to
## one of the side's own fields.

## How far ahead of its spot toward the enemy an engineer mines.
const AHEAD_M := 250.0
## How far from the aim point a road may be.
const ROAD_SEARCH_M := 300.0
## No mining with a seen enemy this close.
const UNDER_FIRE_M := 800.0

var side: Stance.Side
var knowledge: SideKnowledge


func _init(p_side: Stance.Side, p_knowledge: SideKnowledge) -> void:
	side = p_side
	knowledge = p_knowledge


## Send idle engineers among [param troops] to mine ahead of their [param anchors]; returns the
## troops not busy with engineer work.
func plan(
	world: SimWorld, troops: Array[SimUnit], anchors: Dictionary[SimUnit, Vector2]
) -> Array[SimUnit]:
	var free: Array[SimUnit] = []
	for u in troops:
		if not world.engineers.tasks.any(func(t: EngineerTask) -> bool: return t.unit == u):
			var anchor: Vector2 = anchors.get(u, u.position_m)
			if not _lay(world, u, anchor):
				free.append(u)
	return free


func _lay(world: SimWorld, u: SimUnit, anchor: Vector2) -> bool:
	if u.stay_put or not u.is_engineer() or u.ammo.get(Ammo.Type.ENGINEER_MINE, 0) < 1:
		return false
	if knowledge.visible().any(
		func(t: SimUnit) -> bool: return t.position_m.distance_to(u.position_m) < UNDER_FIRE_M
	):
		return false
	var threat := knowledge.nearest(anchor)
	var aim := anchor
	if threat.is_finite():
		aim = anchor + (threat - anchor).normalized() * minf(AHEAD_M, anchor.distance_to(threat))
	var site := road_near(world, aim, ROAD_SEARCH_M)
	if not site.is_finite():
		if not threat.is_finite():
			return false
		site = aim
	var spacing := EngineerSystem.MINEFIELD_RADIUS_M * 2.0
	for z in world.zones_of(SimZone.Kind.MINEFIELD):
		if z.side == side and z.centre_m.distance_to(site) < spacing:
			return false
	return world.orders.engineer(u, EngineerTask.Kind.MINE, site) == SimOrders.Result.OK


## The point on a road nearest [param p] within [param radius_m]; INF if there is none.
static func road_near(world: SimWorld, p: Vector2, radius_m: float) -> Vector2:
	var best := Vector2.INF
	for line in world.terrain.lines_near(p, radius_m):
		if line.brush.road_bias >= 1.0:
			continue
		var pts := line.line.points
		for i in range(1, pts.size()):
			var q := Geometry2D.get_closest_point_to_segment(p, pts[i - 1], pts[i])
			if q.distance_to(p) <= radius_m and q.distance_to(p) < best.distance_to(p):
				best = q
	return best

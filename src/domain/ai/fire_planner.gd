class_name FirePlanner
extends RefCounted
## A commander's fire support: each idle gun fires three HE rounds at an enemy its side sees
## now, the one nearest its own units first, never danger close and not twice on one spot
## within [constant REFIRE_S].

## No fire on targets this close to own units.
const DANGER_CLOSE_M := 250.0
## No second fire mission within 200 m of a spot this soon.
const REFIRE_S := 90.0

var side: Stance.Side
var knowledge: SideKnowledge

var _fired: Array[Vector3] = []  # x, y: where; z: when


func _init(p_side: Stance.Side, p_knowledge: SideKnowledge) -> void:
	side = p_side
	knowledge = p_knowledge


## Order fire missions for the idle [param guns].
func plan(world: SimWorld, guns: Array[SimUnit]) -> void:
	_fired = _fired.filter(func(f: Vector3) -> bool: return world.time_s - f.z < REFIRE_S)
	var own := world.active_on(side)
	var centre := Commander.centroid(own)
	var targets := knowledge.visible()
	targets.sort_custom(
		func(a: SimUnit, b: SimUnit) -> bool:
			return a.position_m.distance_to(centre) < b.position_m.distance_to(centre)
	)
	for g in guns:
		if world.artillery.missions.any(func(m: FireMission) -> bool: return m.unit == g):
			continue
		for t in targets:
			var at := t.position_m
			var close := own.any(
				func(o: SimUnit) -> bool: return o.position_m.distance_to(at) < DANGER_CLOSE_M
			)
			var recent := _fired.any(
				func(f: Vector3) -> bool: return Vector2(f.x, f.y).distance_to(at) < 200.0
			)
			if close or recent:
				continue
			if world.orders.fire(g, at, SimOrders.FireKind.HE, 3) == SimOrders.Result.OK:
				_fired.append(Vector3(at.x, at.y, world.time_s))
				break

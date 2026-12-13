class_name HazardSystem
extends SimSystem
## Environmental trouble on the move (the old game had this code but never ran it).
##
## In poor visibility (night, fog, rain) a moving unit may get lost: it wanders and slows until
## it finds its bearings (time, a friendly unit nearby, a named landmark). Vehicles on rough
## ground may bog down, and stay stuck for a while if they cannot free themselves. Risks are
## rates per minute, so they do not depend on the tick rate.

## Visibility (0–1) at or above which nobody gets lost.
const SAFE_VISIBILITY := 0.5
## Chance per minute of getting lost in no visibility, before terrain, behaviour and route.
const LOST_PER_MIN := 1.0
## A lost unit recovers after this long, or sooner near a friend or a landmark.
const RECOVER_AFTER_S := 30.0
const FRIEND_NEAR_M := 300.0
const LANDMARK_M := 25.0
## Wander speed range of a lost unit, metres per second.
const DRIFT_MPS := Vector2(0.5, 2.0)
## Chance per minute of bogging down on the roughest ground, for tracked vehicles; wheeled ones
## risk WHEELED_BOG times that, and twice as much in rain over 5 mm/h.
const BOG_PER_MIN := 0.1
const WHEELED_BOG := 1.5
## A bogged unit may free itself after UNBOG_AFTER_S (chance per second), else gets stuck at
## STUCK_AFTER_S for STUCK_FOR_S.
const UNBOG_AFTER_S := 10.0
const UNBOG_PER_S := 0.25
const STUCK_AFTER_S := 20.0
const STUCK_FOR_S := 120.0


func tick(world: SimWorld, dt: float) -> void:
	for u in world.units:
		if not u.is_active():
			continue
		if u.hazard != SimUnit.Hazard.NONE:
			u.hazard_s += dt
		match u.hazard:
			SimUnit.Hazard.NONE:
				if u.is_moving():
					_maybe_start(world, u, dt)
			SimUnit.Hazard.LOST:
				if (
					u.hazard_s >= RECOVER_AFTER_S
					or visibility(world, u.position_m) >= SAFE_VISIBILITY
				):
					_set_hazard(world, u, SimUnit.Hazard.NONE)
				elif _friend_near(world, u) or _landmark_near(world, u):
					_set_hazard(world, u, SimUnit.Hazard.NONE)
			SimUnit.Hazard.BOGGED:
				if u.hazard_s >= STUCK_AFTER_S:
					_set_hazard(world, u, SimUnit.Hazard.STUCK)
				elif u.hazard_s >= UNBOG_AFTER_S and _chance(world, UNBOG_PER_S * dt):
					_set_hazard(world, u, SimUnit.Hazard.NONE)
			SimUnit.Hazard.STUCK:
				if u.hazard_s >= STUCK_FOR_S:
					_set_hazard(world, u, SimUnit.Hazard.NONE)


## How well a unit at [param p_m] can find its way, 0–1: light, fog and rain.
static func visibility(world: SimWorld, p_m: Vector2) -> float:
	var fog := clampf(world.weather.fog_m / 2000.0, 0.0, 1.0)
	var rain := 1.0 - 0.3 * clampf(world.weather.rain / 50.0, 0.0, 1.0)
	return world.light_at(p_m) * fog * rain


## 0–1 measure of how hard a route is to follow: long and winding is hard (old formula).
static func route_complexity(path: PackedVector2Array) -> float:
	var length := 0.0
	var turns := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
		if i >= 2:
			var a := (path[i - 1] - path[i - 2]).normalized()
			var b := (path[i] - path[i - 1]).normalized()
			turns += acos(clampf(a.dot(b), -1.0, 1.0))
	return clampf(
		clampf(length / 1000.0, 0.0, 1.0) * 0.6 + clampf(turns / PI, 0.0, 1.0) * 0.4, 0.0, 1.0
	)


func _maybe_start(world: SimWorld, u: SimUnit, dt: float) -> void:
	var grid := world.navigation.grid(u.template.mobility, u.mover.road_weight)
	var cost := 1.0 if grid.is_blocked(u.position_m) else grid.cost_at(u.position_m)
	var vis := visibility(world, u.position_m)
	var lost := clampf(SAFE_VISIBILITY - vis, 0.0, SAFE_VISIBILITY) / SAFE_VISIBILITY * LOST_PER_MIN
	lost *= clampf(0.8 + (cost - 1.0) * 0.2, 0.5, 1.5)
	lost *= _behaviour_factor(u.behaviour)
	lost *= 0.5 + 0.5 * route_complexity(u.mover.remaining(u.position_m))
	if _chance(world, lost * dt / 60.0):
		_set_hazard(world, u, SimUnit.Hazard.LOST)
		return
	var bog := BOG_PER_MIN * clampf(cost - 1.0, 0.0, 1.0)
	match u.template.mobility:
		Mobility.Profile.WHEELED:
			bog *= WHEELED_BOG
		Mobility.Profile.FOOT, Mobility.Profile.RIVERINE:
			bog = 0.0
	if world.weather.rain > 5.0:
		bog *= 2.0
	if _chance(world, bog * dt / 60.0):
		_set_hazard(world, u, SimUnit.Hazard.BOGGED)


func _set_hazard(world: SimWorld, u: SimUnit, next: SimUnit.Hazard) -> void:
	var prev := u.hazard
	u.hazard = next
	u.hazard_s = 0.0
	u.drift_mps = Vector2.ZERO
	if next == SimUnit.Hazard.LOST:
		var angle := world.rng.randf_range(0.0, TAU)
		u.drift_mps = Vector2.RIGHT.rotated(angle) * world.rng.randf_range(DRIFT_MPS.x, DRIFT_MPS.y)
	world.events.hazard_changed.emit(u, prev, next)
	if next == SimUnit.Hazard.NONE and u.mover.has_destination():
		var m := u.mover
		world.movement.plan(world, u, m.destination_m, m.road_weight, m.direct)


func _friend_near(world: SimWorld, u: SimUnit) -> bool:
	for o in world.active_on(u.side):
		if o != u and o.position_m.distance_to(u.position_m) <= FRIEND_NEAR_M:
			return true
	return false


func _landmark_near(world: SimWorld, u: SimUnit) -> bool:
	for label in world.terrain_data.labels:
		if label.pos.distance_to(u.position_m) <= LANDMARK_M:
			return true
	return false


# Per-chance roll for a probability that may exceed 1 over a long tick.
static func _chance(world: SimWorld, p: float) -> bool:
	return p > 0.0 and world.rng.randf() < 1.0 - exp(-p)


static func _behaviour_factor(b: Stance.Behaviour) -> float:
	match b:
		Stance.Behaviour.CARELESS:
			return 1.25
		Stance.Behaviour.AWARE:
			return 0.9
		Stance.Behaviour.COMBAT:
			return 0.85
		Stance.Behaviour.STEALTH:
			return 0.7
	return 1.0

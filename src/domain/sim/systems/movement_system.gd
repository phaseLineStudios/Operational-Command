class_name MovementSystem
extends SimSystem
## Moves units along their paths at a speed set by terrain, roads, fuel, behaviour and hazards.
##
## Units halt while under fire (unless attacking, falling back or fleeing), out of fuel or stuck,
## and carry on
## when that passes.

## Units hit this recently halt.
const UNDER_FIRE_S := 10.0
## Recompute arrival estimates every this many ticks.
const ETA_EVERY_TICKS := 5
## Closer than this to the goal counts as there.
const ARRIVE_M := 1.0
## Speed with critically low fuel.
const FUEL_CRITICAL_SPEED := 0.6
## Speed while lost / bogged down.
const LOST_SPEED := 0.8
const BOGGED_SPEED := 0.4


## Plan a move for [param u]; false (and the old move kept) when there is no way there.
func plan(
	world: SimWorld, u: SimUnit, destination: Vector2, route: PathGrid.Route, direct: bool
) -> bool:
	if u.template.speed_kph <= 0.0:
		return false
	var dest := destination.clamp(Vector2.ZERO, world.terrain.size_m())
	var path := PackedVector2Array([dest])
	if not direct and u.position_m.distance_to(dest) > ARRIVE_M:
		var grid := world.paths.grid_for(u, route)
		path = grid.find_path_m(u.position_m, dest)
		if path.is_empty():
			return false
		path.remove_at(0)  # the cell the unit is already in
		if not grid.is_blocked(dest):
			path.append(dest)
	Loadout.leave_immobilised(u)
	u.mover.start(path, dest, route, direct)
	u.mover.eta_s = eta_s(world, u)
	return true


func tick(world: SimWorld, dt: float) -> void:
	for u in world.units:
		u.moved_m = 0.0
		u.climb_m = 0.0
		if not u.is_active():
			continue
		var m := u.mover
		if m.state == UnitMover.State.MOVING or m.state == UnitMover.State.PAUSED:
			if must_halt(world, u):
				m.pause()
			else:
				m.resume()
		_mounting(world, u)
		if m.state == UnitMover.State.MOVING:
			_step(world, u, dt)
		u.stationary_s = 0.0 if u.moved_m > 0.01 else u.stationary_s + dt


# Teams left to themselves get in to move and out to fight: out when the unit stands to
# defend, scout or under fire, in when it moves on.
func _mounting(world: SimWorld, u: SimUnit) -> void:
	if u.mounting != SimUnit.Mounting.AUTO or u.teams.is_empty():
		return
	if u.is_moving():
		Loadout.mount(u)
	elif (
		u.posture == SimUnit.Posture.DEFEND
		or u.posture == SimUnit.Posture.RECON
		or world.time_s - u.last_hit_s < UNDER_FIRE_S
	):
		Loadout.dismount(u)


## [param u] cannot go on right now (no fuel, stuck, or pinned down by fire).
func must_halt(world: SimWorld, u: SimUnit) -> bool:
	if u.fuel_level() == SimUnit.Level.EMPTY or u.hazard == SimUnit.Hazard.STUCK:
		return true
	if u.morale_state() == SimUnit.MoraleState.BROKEN or u.posture == SimUnit.Posture.ATTACK:
		return false
	if u.mover.withdrawing:
		return false
	return world.time_s - u.last_hit_s < UNDER_FIRE_S


## Metres per second [param u] would move at its position, all modifiers applied.
func speed_mps(world: SimWorld, u: SimUnit) -> float:
	var grid := world.navigation.grid(u.mobility(), PathGrid.Route.SHORTEST)
	var cost := 1.0 if grid.is_blocked(u.position_m) else grid.cost_at(u.position_m)
	return base_speed_mps(u) / maxf(cost, 0.001)


## Speed on open ground: the template's speed with fuel, behaviour and hazard modifiers.
func base_speed_mps(u: SimUnit) -> float:
	var v := u.speed_kph() / 3.6
	if u.fuel_level() == SimUnit.Level.CRITICAL:
		v *= FUEL_CRITICAL_SPEED
	v *= behaviour_speed(u.behaviour)
	match u.hazard:
		SimUnit.Hazard.LOST:
			v *= LOST_SPEED
		SimUnit.Hazard.BOGGED:
			v *= BOGGED_SPEED
		SimUnit.Hazard.STUCK:
			v = 0.0
	return v


## Seconds to the destination along the remaining path; INF when the way is blocked.
func eta_s(world: SimWorld, u: SimUnit) -> float:
	var grid := world.navigation.grid(u.mobility(), PathGrid.Route.SHORTEST)
	return grid.travel_time_s(u.mover.remaining(u.position_m), base_speed_mps(u))


## Speed factor of acting this way (the old AI's mapping, now for every unit).
static func behaviour_speed(b: Stance.Behaviour) -> float:
	match b:
		Stance.Behaviour.CARELESS:
			return 1.25
		Stance.Behaviour.AWARE:
			return 0.85
		Stance.Behaviour.COMBAT:
			return 0.75
		Stance.Behaviour.STEALTH:
			return 0.6
	return 1.0


func _step(world: SimWorld, u: SimUnit, dt: float) -> void:
	var m := u.mover
	var speed := speed_mps(world, u)
	if speed <= 0.0:
		return
	var grid := world.navigation.grid(u.mobility(), PathGrid.Route.SHORTEST)
	var before := u.position_m
	var after := m.advance(before, speed * dt) + u.drift_mps * dt
	after = after.clamp(Vector2.ZERO, world.terrain.size_m())
	if grid.is_blocked(after) and not grid.is_blocked(before):
		m.state = UnitMover.State.BLOCKED
		world.events.move_blocked.emit(u)
		return
	u.position_m = after
	u.moved_m = before.distance_to(after)
	if u.moved_m > 0.0:
		u.facing_rad = (after - before).angle()
	u.climb_m = maxf(
		0.0, world.terrain.elevation_m_at(after) - world.terrain.elevation_m_at(before)
	)
	if m.state == UnitMover.State.ARRIVED:
		m.eta_s = 0.0
		world.events.move_arrived.emit(u)
	elif world.ticks % ETA_EVERY_TICKS == 0:
		m.eta_s = eta_s(world, u)

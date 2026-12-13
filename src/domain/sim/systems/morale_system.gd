class_name MoraleSystem
extends SimSystem
## Per-unit morale. Losses, being under fire and nearby units falling lower it; rest out of
## contact restores it. Shaken units fire slower and hit less (see [CombatSystem]); broken
## units ignore orders and fall back, and surrender when weak and still in contact.

## Morale lost per casualty.
const PER_CASUALTY := 0.015
## Morale lost per second while under fire.
const UNDER_FIRE_PER_S := 0.002
## Units within this distance feel a unit being destroyed or surrendering.
const NEARBY_M := 500.0
## Morale change of nearby friends / enemies when a unit falls, and of the unit that did it.
const FRIEND_FALLS := -0.05
const ENEMY_FALLS := 0.05
const VICTOR_BONUS := 0.1
## Out of contact this long, standing still, a unit recovers at REST_PER_S up to its template's
## morale.
const REST_AFTER_S := 60.0
const REST_PER_S := 0.004
## Drain per second in heavy rain (over 10 mm/h), thick fog (under 1 km) and high wind (15 m/s).
const RAIN_PER_S := 0.00004
const FOG_PER_S := 0.00002
const WIND_PER_S := 0.00002
## How far a broken unit falls back.
const FALL_BACK_M := 500.0
## A broken unit in contact below this share of its strength surrenders.
const SURRENDER_BELOW := 1.0 / 3.0


func tick(world: SimWorld, dt: float) -> void:
	var w := world.weather
	var drain := 0.0
	if w.rain > 10.0:
		drain += RAIN_PER_S
	if w.fog_m < 1000.0:
		drain += FOG_PER_S
	if w.wind_speed_m > 15.0:
		drain += WIND_PER_S
	for u in world.units:
		if not u.is_active():
			continue
		var d := -drain * dt
		if _under_fire(world, u):
			d -= UNDER_FIRE_PER_S * dt
		elif _resting(world, u) and u.morale < u.template.morale:
			d = minf(REST_PER_S * dt, u.template.morale - u.morale)
		shift(world, u, d)
		if u.morale_state() == SimUnit.MoraleState.BROKEN:
			_act_broken(world, u)


## Change [param u]'s morale by [param delta], announcing a change of band.
func shift(world: SimWorld, u: SimUnit, delta: float) -> void:
	var before := u.morale_state()
	u.morale = clampf(u.morale + delta, 0.0, 1.0)
	if u.morale_state() != before:
		world.events.morale_changed.emit(u, before, u.morale_state())


## [param u] lost [param n] soldiers.
func on_casualties(world: SimWorld, u: SimUnit, n: int) -> void:
	shift(world, u, -PER_CASUALTY * n)


## [param fallen] was destroyed or surrendered, brought down by [param victor] if known.
func on_unit_lost(world: SimWorld, fallen: SimUnit, victor: SimUnit) -> void:
	for o in world.units:
		if o == fallen or not o.is_active():
			continue
		if o.position_m.distance_to(fallen.position_m) <= NEARBY_M:
			shift(world, o, FRIEND_FALLS if o.side == fallen.side else ENEMY_FALLS)
	if victor and victor.is_active():
		shift(world, victor, VICTOR_BONUS)


func _act_broken(world: SimWorld, u: SimUnit) -> void:
	var in_contact := _under_fire(world, u) or not world.spotting.targets_of(u).is_empty()
	if not in_contact:
		return
	if u.strength_ratio() < SURRENDER_BELOW:
		u.surrendered = true
		u.mover.stop()
		world.events.unit_surrendered.emit(u)
		on_unit_lost(world, u, null)
	elif not u.mover.has_destination():
		u.posture = SimUnit.Posture.NONE
		world.movement.plan(
			world, u, world.orders.retreat_point(u, FALL_BACK_M), PathGrid.Route.SHORTEST, false
		)


func _under_fire(world: SimWorld, u: SimUnit) -> bool:
	return world.time_s - u.last_hit_s < MovementSystem.UNDER_FIRE_S


func _resting(world: SimWorld, u: SimUnit) -> bool:
	return (
		world.time_s - u.last_hit_s >= REST_AFTER_S
		and not u.is_moving()
		and world.spotting.targets_of(u).is_empty()
	)

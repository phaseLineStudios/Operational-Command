class_name VehicleDamage
extends RefCounted
## A round striking a vehicle: penetration against the armour it shows the shooter, then what a
## penetration does to the vehicle, its crew and anyone riding in it.

## A shot within this angle either side of where the vehicle faces strikes the front armour.
const FRONT_ARC := PI / 3.0
## What a rifle or machine-gun bullet counts as against armour, mm: through trucks, not carriers.
const BALL_MM := 3.0
## Penetration varies by this share either way from shot to shot.
const PENETRATION_SPREAD := 0.15
## Chance a penetration destroys the vehicle, at a bare penetration and at the most.
const KILL_CHANCE := Vector2(0.3, 0.8)
## Chance a bullet through an unarmoured vehicle destroys it.
const BALL_KILL_CHANCE := 0.15
## Chance each man inside is a casualty when the vehicle is destroyed; else they bail out.
const DESTROYED_CASUALTY := 0.5
## Chance a penetration that leaves the vehicle running still hurts one of the crew.
const CREW_HURT := 0.3
## Morale a unit loses with each vehicle destroyed, besides the men.
const VEHICLE_LOST_MORALE := 0.05


## Which armour of [param v] in [param target] faces a shot from [param from_m]: front or not.
static func is_front(target: SimUnit, from_m: Vector2) -> bool:
	var to_shooter := (from_m - target.position_m).angle()
	return absf(angle_difference(target.facing_rad, to_shooter)) <= FRONT_ARC


## How far [param w] goes into armour at [param range_m], mm ([constant BALL_MM] for bullets).
static func penetration(w: WeaponData, range_m: float) -> float:
	return BALL_MM if w.penetrator == WeaponData.Penetrator.NONE else w.penetration_at(range_m)


## Whether [param w] can go through the thinnest armour of any working vehicle of [param d].
static func can_hurt(w: WeaponData, d: SimUnit, range_m: float) -> bool:
	var pen := penetration(w, range_m) * (1.0 + PENETRATION_SPREAD)
	for v in d.vehicles:
		if v.state != SimVehicle.State.DESTROYED and pen > v.data.armour_mm(false, w.penetrator):
			return true
	return false


## [param w] fired by [param a] strikes [param v] of [param d] at [param range_m].
static func strike(
	world: SimWorld, a: SimUnit, w: WeaponData, d: SimUnit, v: SimVehicle, range_m: float
) -> void:
	var armour := v.data.armour_mm(is_front(d, a.position_m), w.penetrator)
	var spread := world.rng.randf_range(1.0 - PENETRATION_SPREAD, 1.0 + PENETRATION_SPREAD)
	var pen := penetration(w, range_m) * spread
	if pen <= armour:
		d.last_hit_s = world.time_s
		d.fired_on_by[a.id] = world.time_s
		return
	if a.miles:  # a laser kill: the vehicle and everyone in it are out of the exercise
		Casualties.apply(world, d, v.crew + _riding(d, v), SimEvents.Cause.DIRECT_FIRE, a)
		return
	var kill := BALL_KILL_CHANCE
	if w.penetrator != WeaponData.Penetrator.NONE:
		kill = clampf(
			KILL_CHANCE.x + 0.2 * (pen / maxf(armour, 1.0) - 1.0), KILL_CHANCE.x, KILL_CHANCE.y
		)
	var r := world.rng.randf()
	var hurt := SimVehicle.State.DESTROYED
	if r >= kill:
		hurt = (
			SimVehicle.State.IMMOBILISED if r < (1.0 + kill) / 2.0 else SimVehicle.State.WEAPONS_OUT
		)
		if v.state != SimVehicle.State.WORKING and v.state != hurt:
			hurt = SimVehicle.State.DESTROYED  # tracks and guns both gone: abandoned
	if hurt == SimVehicle.State.DESTROYED:
		destroy(world, d, v, SimEvents.Cause.DIRECT_FIRE, a)
		return
	v.state = hurt
	world.events.vehicle_damaged.emit(d, v, a)
	if world.rng.randf() < CREW_HURT:
		Casualties.apply(world, d, 1, SimEvents.Cause.DIRECT_FIRE, a, null, v)


## [param v] of [param u] is knocked out: its rounds are lost, some of those inside become
## casualties, the rest get out on foot (the crew as a team of their own).
static func destroy(
	world: SimWorld, u: SimUnit, v: SimVehicle, cause: SimEvents.Cause, source: SimUnit
) -> void:
	v.state = SimVehicle.State.DESTROYED
	for w in v.weapons:
		w.rounds = 0
	world.events.vehicle_damaged.emit(u, v, source)
	world.morale.shift(world, u, -VEHICLE_LOST_MORALE)
	for t in Loadout.riders(u, v):
		t.vehicle = null
		Casualties.apply(world, u, _dead(world, t.men), cause, source, t)
	var crew := v.crew
	Casualties.apply(world, u, _dead(world, crew), cause, source, null, v)
	if v.crew > 0 and u.is_alive():
		u.teams.append(SimTeam.new("Crew of %s" % v.data.title, v.crew, []))
		v.crew = 0


static func _dead(world: SimWorld, men: int) -> int:
	var n := 0
	for i in men:
		if world.rng.randf() < DESTROYED_CASUALTY:
			n += 1
	return n


static func _riding(u: SimUnit, v: SimVehicle) -> int:
	var n := 0
	for t in Loadout.riders(u, v):
		n += t.men
	return n

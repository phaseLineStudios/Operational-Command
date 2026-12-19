class_name Casualties
extends RefCounted
## Taking losses: the one place strength, wounded, cohesion and equipment go down, so direct
## fire, artillery and mines all have the same knock-on effects on morale.

## Share of losses that are wounded rather than killed (for the debrief).
const WOUNDED_SHARE := 0.6
## Cohesion and equipment lost per casualty.
const COHESION_PER_LOSS := 0.01
const EQUIPMENT_PER_LOSS := 0.01


## [param u] loses up to [param n] soldiers to [param cause], fired by [param source] if known:
## from [param team] or the crew of [param vehicle] when given, else teams first, then crews.
## Returns the soldiers actually lost.
static func apply(
	world: SimWorld,
	u: SimUnit,
	n: int,
	cause: SimEvents.Cause,
	source: SimUnit = null,
	team: SimTeam = null,
	vehicle: SimVehicle = null
) -> int:
	if n <= 0 or not u.is_alive() or (u.miles_out() and source and source.miles):
		return 0
	if source and source.miles:
		return _miles_hit(world, u, n, source)
	var loss := mini(n, ceili(u.strength))
	if team:
		loss = mini(loss, team.men)
		team.men -= loss
	elif vehicle:
		loss = mini(loss, vehicle.crew)
		vehicle.crew -= loss
	else:
		Loadout.lose_men(u, loss)
	if loss <= 0:
		return 0
	u.injured += roundf(loss * WOUNDED_SHARE)
	u.cohesion = clampf(u.cohesion - COHESION_PER_LOSS * loss, 0.0, 1.0)
	u.equipment = clampf(u.equipment - EQUIPMENT_PER_LOSS * loss, 0.0, 1.0)
	u.last_hit_s = world.time_s
	if source:
		u.fired_on_by[source.id] = world.time_s
	world.events.unit_damaged.emit(u, loss, cause, source)
	world.morale.on_casualties(world, u, loss)
	if u.strength <= 0.0:
		u.mover.stop()
		world.events.unit_destroyed.emit(u)
		world.morale.on_unit_lost(world, u, source)
	return loss


## Turn an expected loss such as 1.4 into 1 or 2, keeping the average.
static func roll(world: SimWorld, expected: float) -> int:
	var whole := floori(expected)
	return whole + (1 if world.rng.randf() < expected - whole else 0)


# Blanks hurt nobody; a laser hit on a unit with MILES counts towards putting it out.
static func _miles_hit(world: SimWorld, u: SimUnit, n: int, source: SimUnit) -> int:
	u.last_hit_s = world.time_s
	u.fired_on_by[source.id] = world.time_s
	if not u.miles:
		return 0
	var loss := mini(n, ceili(u.strength - u.miles_loss))
	u.miles_loss += loss
	if u.miles_out():
		u.mover.stop()
		world.events.miles_killed.emit(u, source)
	return loss

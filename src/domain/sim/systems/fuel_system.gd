class_name FuelSystem
extends SimSystem
## Fuel use of vehicles: a little while standing, more per metre, more uphill. Foot units walk.

## Fuel burnt per second with the engine running.
const IDLE_BURN_PER_S := 0.001
## Fuel burnt per metre driven on the flat: a full tank lasts 50 km.
const MOVE_BURN_PER_M := 0.002
## Extra burn at full climb: 1 + SLOPE_K.
const SLOPE_K := 0.25
## Grade (rise over run) that counts as a full climb.
const FULL_CLIMB_GRADE := 0.2


func tick(world: SimWorld, dt: float) -> void:
	for u in world.units:
		if not u.is_active() or not u.uses_fuel() or u.fuel <= 0.0:
			continue
		var grade := u.climb_m / maxf(u.moved_m, 0.001)
		var slope := 1.0 + SLOPE_K * clampf(grade / FULL_CLIMB_GRADE, 0.0, 1.0)
		var before := u.fuel_level()
		u.fuel = maxf(0.0, u.fuel - IDLE_BURN_PER_S * dt - MOVE_BURN_PER_M * u.moved_m * slope)
		var after := u.fuel_level()
		if after != before:
			world.events.fuel_level_changed.emit(u, after)

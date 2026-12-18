class_name CombatSystem
extends SimSystem
## Direct fire. Each unit fires at the nearest enemy it sees within range, as its fire discipline
## allows, every few seconds; damage follows the old formulas (weapons, strength, morale,
## cohesion, equipment, terrain, elevation, weather) with per-unit state.

## Seconds between shots before ammunition and morale penalties.
const BASE_CYCLE_S := 4.0
## A unit holding fire unless fired upon may answer for this long after being shot at.
const RETURN_FIRE_S := 5.0
## Attack every soldier adds on top of the weapons.
const PER_SOLDIER_ATTACK := 0.08
## Shaken units fire this much slower and hit this much less hard.
const SHAKEN_CYCLE := 1.5
const SHAKEN_POWER := 0.8
## A defending unit counts as dug in after standing still this long.
const DUG_IN_AFTER_S := 60.0


func tick(world: SimWorld, _dt: float) -> void:
	for a in world.units:
		if not a.is_active() or a.morale_state() == SimUnit.MoraleState.BROKEN:
			continue
		if world.time_s < a.next_shot_s:
			continue
		var target := _pick_target(world, a)
		if target:
			fire(world, a, target)


## [param a] fires one shot at [param d]. Returns the casualties caused.
func fire(world: SimWorld, a: SimUnit, d: SimUnit) -> int:
	var f := factors(world, a, d)
	if f.x < world.effects.min_accuracy:
		a.next_shot_s = world.time_s + BASE_CYCLE_S
		return 0
	var ammo := _pick_ammo(world, a, d)
	if ammo.x == -2:
		return 0  # every weapon is out of ammunition
	var type := ammo.x as Ammo.Type
	var power := 1.0
	var cycle := 1.0
	if type != Ammo.Type.NONE:
		match a.ammo_level(type):
			SimUnit.Level.LOW:
				power = 0.8
				cycle = 1.25
			SimUnit.Level.CRITICAL:
				power = 0.5
				cycle = 1.5
		if a.template.ammo_caps.get(type, 0) > 0 and not a.miles:  # blanks are not counted
			SupplySystem.change_ammo(world, a, type, -ammo.y)
	if a.miles:  # MILES hits take its weapons out one by one
		power *= 1.0 - a.miles_loss / maxf(a.strength, 1.0)
	if a.morale_state() == SimUnit.MoraleState.SHAKEN:
		power *= SHAKEN_POWER
		cycle *= SHAKEN_CYCLE
	a.next_shot_s = world.time_s + BASE_CYCLE_S * cycle
	var hit := mitigate(attack_power(world, a) * f.x * f.y * power, defence_value(d))
	world.events.unit_fired.emit(a, d, type)
	var loss := Casualties.apply(
		world, d, maxi(1, floori(hit * 0.1 / maxf(d.strength, 1.0))), SimEvents.Cause.DIRECT_FIRE, a
	)
	_damage_vehicles(world, a, d, hit, type)
	return loss


## Accuracy (x) and damage (y) multipliers of [param a] firing at [param d]: woods, cover,
## concealment, height, light, weather, moving, dug in. Accuracy 0 when it cannot see.
func factors(world: SimWorld, a: SimUnit, d: SimUnit) -> Vector2:
	var cfg := world.effects
	var atten := world.los.trace(a.position_m, d.position_m)
	if is_inf(atten):
		return Vector2.ZERO
	var range_m := a.position_m.distance_to(d.position_m)
	var dh := clampf(
		world.terrain.elevation_m_at(a.position_m) - world.terrain.elevation_m_at(d.position_m),
		-cfg.elev_cap_m,
		cfg.elev_cap_m
	)
	var acc := 1.0 + cfg.k_elev_acc_per_m * dh
	acc *= world.los.concealment_factor(d.position_m, range_m)
	acc *= exp(-atten)
	acc *= world.light_at(d.position_m)
	acc *= 1.0 - world.los.weather_severity() * cfg.weather_acc_penalty_at_severity1
	if a.is_moving():
		acc *= 1.0 - cfg.moving_fire_penalty
	var dmg := 1.0
	var brush := world.terrain.area_brush_at(d.position_m)
	if brush:
		dmg *= 1.0 - clampf(brush.cover_reduction, 0.0, 1.0) * cfg.cover_damage_scale
	if is_dug_in(d):
		dmg *= 1.0 - cfg.dug_in_cover_bonus
	return Vector2(maxf(acc, 0.0), maxf(dmg, cfg.min_damage))


## Firepower of [param u]: its weapons scaled by strength left, plus every soldier's rifle, then
## morale, cohesion, equipment and moving.
func attack_power(world: SimWorld, u: SimUnit) -> float:
	var weapons := weapons_damage(u.template, world.ammo_table)
	var p := weapons * u.strength_ratio() + u.strength * PER_SOLDIER_ATTACK
	p *= clampf(u.morale, 0.1, 1.25)
	p *= lerpf(0.35, 1.0, u.cohesion)
	p *= lerpf(0.4, 1.0, u.equipment)
	return p * (0.9 if u.is_moving() else 1.0)


## Damage of [param t]'s weapons at full strength (ammunition from [param table]).
static func weapons_damage(t: UnitData, table: AmmoDamageTable) -> float:
	var out := 0.0
	for item in t.equipment_in(EquipmentItem.Category.WEAPON):
		if item.ammo != Ammo.Type.NONE:
			out += table.effect(item.ammo).damage * maxi(item.count, 1)
	return out


## Firepower of a fresh, full-strength [param t] standing still: what the unit editor shows.
static func fresh_attack(t: UnitData, table: AmmoDamageTable) -> float:
	return (
		(weapons_damage(t, table) + t.strength * PER_SOLDIER_ATTACK) * clampf(t.morale, 0.1, 1.25)
	)


## How well [param u] shrugs off fire.
static func defence_value(u: SimUnit) -> float:
	var v := maxf(u.template.defense, 0.0)
	v *= lerpf(0.4, 1.0, u.morale)
	v *= lerpf(0.4, 1.0, u.cohesion)
	v *= lerpf(0.35, 1.0, u.equipment)
	return v * (0.75 if u.is_moving() else 1.0)


## Attack left after defence: at most 85 % is stopped, at least 5 % gets through.
static func mitigate(attack: float, defence: float) -> float:
	if attack <= 0.0:
		return 0.0
	var stopped := clampf(defence / (defence + attack), 0.0, 0.85) if defence > 0.0 else 0.0
	return maxf(attack * (1.0 - stopped), attack * 0.05)


## Defending and has stood still long enough to dig in.
static func is_dug_in(u: SimUnit) -> bool:
	return u.posture == SimUnit.Posture.DEFEND and u.stationary_s >= DUG_IN_AFTER_S


## [param a]'s fire discipline lets it shoot at [param d] now.
static func may_fire_at(world: SimWorld, a: SimUnit, d: SimUnit) -> bool:
	if a.combat_mode == Stance.CombatMode.FORCED_HOLD_FIRE:
		return false
	var return_only := (
		a.combat_mode == Stance.CombatMode.DO_NOT_FIRE_UNLESS_FIRED_UPON
		or a.posture == SimUnit.Posture.RECON
	)
	if return_only:
		return world.time_s - a.fired_on_by.get(d.id, -INF) < RETURN_FIRE_S
	return true


func _pick_target(world: SimWorld, a: SimUnit) -> SimUnit:
	var reach := a.template.range_m + 0.5
	if a.template.range_m <= 0.0:
		return null
	var best: SimUnit = null
	var best_d := INF
	for d in world.spotting.targets_of(a):
		var dist := a.position_m.distance_to(d.position_m)
		var hittable := d.is_active() or (d.is_alive() and not a.miles)  # live rounds hit MILES-out
		if dist <= reach and dist < best_d and hittable and may_fire_at(world, a, d):
			best = d
			best_d = dist
	return best


# x: ammo type to use (NONE = rifles only, -2 = no weapon empty-free and in range); y: rounds,
# every weapon of that type in range firing its burst. Against vehicles prefers anti-vehicle
# weapons, against anything else the others; then the type with the most weapons in range.
func _pick_ammo(world: SimWorld, a: SimUnit, d: SimUnit) -> Vector2i:
	var counts: Dictionary[Ammo.Type, int] = {}
	var rounds: Dictionary[Ammo.Type, int] = {}
	var dist := a.position_m.distance_to(d.position_m)
	var armed := false
	for item in a.template.equipment_in(EquipmentItem.Category.WEAPON):
		if item.ammo != Ammo.Type.NONE and not Ammo.is_indirect(item.ammo):
			armed = true
			if not item.reaches(dist, a.template.range_m):
				continue
			counts[item.ammo] = counts.get(item.ammo, 0) + maxi(item.count, 1)
			var so_far: int = rounds.get(item.ammo, 0)
			rounds[item.ammo] = so_far + maxi(item.count, 1) * item.rounds_per_shot()
	if counts.is_empty():
		return Vector2i(-2 if armed else Ammo.Type.NONE, 0)
	var best := -2
	var best_score := -INF
	var want_av := d.is_vehicle()
	for t: Ammo.Type in counts:
		if a.template.ammo_caps.get(t, 0) > 0 and a.ammo.get(t, 0) <= 0:
			continue
		var e := world.ammo_table.effect(t)
		var score := float(counts[t])
		if want_av == e.anti_vehicle:  # anti-tank weapons for vehicles, the rest for the others
			score += 1000.0 + (e.vehicle_damage if want_av else 0.0)
		if score > best_score:
			best = t
			best_score = score
	var fired: int = rounds.get(best, 1)
	return Vector2i(best, maxi(fired, 1))


# Armour damage from the ammunition actually fired; rifles (NONE) and soft rounds do none.
func _damage_vehicles(world: SimWorld, a: SimUnit, d: SimUnit, hit: float, ammo: Ammo.Type) -> void:
	if not d.is_alive() or not d.is_vehicle() or ammo == Ammo.Type.NONE or a.miles:
		return
	var e := world.ammo_table.effect(ammo)
	if not e.anti_vehicle or e.vehicle_damage <= 0.0:
		return
	var vd := hit * clampf(e.vehicle_damage * 0.05, 0.25, 3.0)
	d.equipment = maxf(d.equipment - clampf(vd * 0.01, 0.0, 1.0), 0.0)
	if d.equipment <= 0.05:
		Casualties.apply(world, d, maxi(1, floori(vd * 0.02)), SimEvents.Cause.DIRECT_FIRE, a)

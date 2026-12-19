class_name CombatSystem
extends SimSystem
## Direct fire, weapon by weapon. Each working weapon fires on its own cycle (its rate of fire)
## at the target among what its unit sees that it is best against: anti-tank weapons at vehicles,
## machine guns and rifles at soldiers on foot and soft vehicles. Its fire control and the range
## set the chance to hit, then light, weather, woods, height and moving. A hit on a vehicle is
## penetration against the armour it shows ([VehicleDamage]); on soldiers on foot it costs men by
## the weapon's burst and their cover. Soldiers inside armour are safe from bullets.

## A unit holding fire unless fired upon may answer for this long after being shot at.
const RETURN_FIRE_S := 5.0
## Shaken units fire this much slower and hit this much less often.
const SHAKEN_CYCLE := 1.5
const SHAKEN_ACCURACY := 0.8
## A defending unit counts as dug in after standing still this long.
const DUG_IN_AFTER_S := 60.0
## Seconds before a weapon with nothing to shoot at looks again.
const IDLE_S := 1.0
## Chance to hit per fire control class: x at point blank, y at the weapon's effective range;
## it falls to nothing at maximum range.
const HIT_CHANCE: Dictionary[WeaponData.FireControl, Vector2] = {
	WeaponData.FireControl.HAND_HELD: Vector2(0.5, 0.1),
	WeaponData.FireControl.OPTICAL: Vector2(0.6, 0.15),
	WeaponData.FireControl.STABILISED: Vector2(0.75, 0.35),
	WeaponData.FireControl.COMPUTED: Vector2(0.85, 0.55),
	WeaponData.FireControl.GUIDED: Vector2(0.9, 0.85),
}
## Seconds a weapon takes to lay on a target it was not aimed at, by fire control: finding it in
## the sight, ranging, aiming. The first shot of a contact comes after its sighting report.
## Labelled estimates (crew drills of the time, not measured).
const AIM_S: Dictionary[WeaponData.FireControl, float] = {
	WeaponData.FireControl.HAND_HELD: 4.0,
	WeaponData.FireControl.OPTICAL: 10.0,
	WeaponData.FireControl.STABILISED: 8.0,
	WeaponData.FireControl.COMPUTED: 6.0,
	WeaponData.FireControl.GUIDED: 8.0,
}
## Share of the moving-fire penalty a stabilised or computed gun still pays.
const STABILISED_MOVING := 0.3
## Soldiers on foot one hit of one round puts down, before cover; a burst counts as the square
## root of its rounds.
const MEN_PER_HIT := 0.4
## Penetration from which a weapon is anti-tank: it looks for vehicles first, mm.
const ANTI_ARMOUR_MM := 50.0


func tick(world: SimWorld, _dt: float) -> void:
	for a in world.units:
		if world.time_s < a.next_shot_s:
			continue
		if not a.is_active() or a.morale_state() == SimUnit.MoraleState.BROKEN:
			a.next_shot_s = world.time_s + IDLE_S
			continue
		fire_ready(world, a)


## Fire every weapon of [param a] that is ready, each at its own best target.
func fire_ready(world: SimWorld, a: SimUnit) -> void:
	var targets := _targets(world, a)
	if targets.is_empty():
		a.next_shot_s = world.time_s + IDLE_S
		return
	var next := world.time_s + IDLE_S * 5.0
	var seen: Dictionary[SimUnit, Vector2] = {}  # line of sight is traced once per target
	for v in a.vehicles:
		if v.crew > 0 and v.state != SimVehicle.State.DESTROYED and not v.miles_out:
			if v.state != SimVehicle.State.WEAPONS_OUT:
				for w in v.weapons:
					next = minf(next, _try(world, a, w, w.count, targets, seen))
	# MILES hits on men are counted for the unit, not the team: its teams lose that share
	var on_foot := 1.0 - _men_out(a) / maxf(a.strength, 1.0) if a.miles else 1.0
	for t in a.teams:
		if t.vehicle == null and t.men > 0:
			for w in t.weapons:
				var count := roundi(mini(w.count, t.men) * on_foot)
				next = minf(next, _try(world, a, w, count, targets, seen))
	a.next_shot_s = next


## [param count] of weapon [param w] of [param a] fire one shot at [param d], with [param f]
## from [method factors] when already known. Returns the casualties caused.
func shoot(
	world: SimWorld, a: SimUnit, w: SimWeapon, count: int, d: SimUnit, f := Vector2.INF
) -> int:
	var data := w.data
	var range_m := a.position_m.distance_to(d.position_m)
	if is_inf(f.x):
		f = factors(world, a, d, false)
	var p := hit_chance(data, range_m) * f.x * lerpf(0.5, 1.0, a.cohesion)
	if a.is_moving():
		var steady := data.fire_control >= WeaponData.FireControl.STABILISED
		p *= 1.0 - world.effects.moving_fire_penalty * (STABILISED_MOVING if steady else 1.0)
	if a.morale_state() == SimUnit.MoraleState.SHAKEN:
		p *= SHAKEN_ACCURACY
	_spend(world, a, w, count)
	if not a.is_moving():
		a.facing_rad = (d.position_m - a.position_m).angle()
	world.events.unit_fired.emit(a, d, data.ammo)
	d.shot_at_s = world.time_s
	d.fired_on_by[a.id] = world.time_s
	var armour := data.penetration_mm >= ANTI_ARMOUR_MM
	var team := Loadout.team_on_foot(d, world.rng)
	if armour or team == null:
		var v := _vehicle_hit(world, data, d, range_m, a.miles)
		if v:
			var before := d.strength
			for i in count:
				if world.rng.randf() < p and v.state != SimVehicle.State.DESTROYED:
					if not (a.miles and v.miles_out):  # a laser kill counts once
						VehicleDamage.strike(world, a, data, d, v, range_m)
			return roundi(before - d.strength)
	if team == null:
		return 0
	var men := count * p * MEN_PER_HIT * sqrt(float(data.rounds_per_shot)) * f.y
	return Casualties.apply(
		world, d, Casualties.roll(world, men), SimEvents.Cause.DIRECT_FIRE, a, team
	)


## Chance one [param w] hits what it aims at [param range_m] away, before the conditions.
static func hit_chance(w: WeaponData, range_m: float) -> float:
	var c: Vector2 = HIT_CHANCE[w.fire_control]
	var eff := maxf(w.effective_range_m, 1.0)
	if range_m <= eff:
		return lerpf(c.x, c.y, range_m / eff)
	return c.y * clampf(1.0 - (range_m - eff) / maxf(w.max_range_m - eff, 1.0), 0.0, 1.0)


## Accuracy (x) and damage (y) multipliers of [param a] firing at [param d]: woods, cover,
## concealment, height, light, weather, moving (unless [param moving] is false), dug in.
## Accuracy 0 when it cannot see.
func factors(world: SimWorld, a: SimUnit, d: SimUnit, moving := true) -> Vector2:
	var cfg := world.effects
	var atten := world.los.trace_units(a, d)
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
	if moving and a.is_moving():
		acc *= 1.0 - cfg.moving_fire_penalty
	var dmg := 1.0
	var brush := world.terrain.area_brush_at(d.position_m)
	if brush:
		dmg *= 1.0 - clampf(brush.cover_reduction, 0.0, 1.0) * cfg.cover_damage_scale
	if is_dug_in(d):
		dmg *= 1.0 - cfg.dug_in_cover_bonus
	return Vector2(maxf(acc, 0.0), maxf(dmg, cfg.min_damage))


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


# Enemies [param a] may shoot at now, nearest first.
func _targets(world: SimWorld, a: SimUnit) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	var reach := a.template.range_m + 0.5
	for d in world.spotting.targets_of(a):
		var hittable := d.is_active() or (d.is_alive() and not a.miles)  # live rounds hit MILES-out
		if (
			hittable
			and a.position_m.distance_to(d.position_m) <= reach
			and may_fire_at(world, a, d)
		):
			out.append(d)
	out.sort_custom(
		func(x: SimUnit, y: SimUnit) -> bool:
			return (
				a.position_m.distance_squared_to(x.position_m)
				< a.position_m.distance_squared_to(y.position_m)
			)
	)
	return out


# Fire [param w] if it is ready and has a target; returns when it may fire next.
func _try(
	world: SimWorld,
	a: SimUnit,
	w: SimWeapon,
	count: int,
	targets: Array[SimUnit],
	seen: Dictionary[SimUnit, Vector2]
) -> float:
	if world.time_s < w.next_s:
		return w.next_s
	var data := w.data
	var idle := world.time_s + IDLE_S
	if count <= 0 or Ammo.is_indirect(data.ammo) or (w.rounds <= 0 and not a.miles):
		return idle
	if data.fire_control == WeaponData.FireControl.GUIDED and a.is_moving():
		return idle  # a missile is fired and steered from the halt
	var d := _best_target(world, a, data, targets, seen)
	if d == null:
		return idle
	if w.aimed_at != d:
		w.aimed_at = d
		w.next_s = world.time_s + AIM_S[data.fire_control]
		return w.next_s
	var range_m := a.position_m.distance_to(d.position_m)
	shoot(world, a, w, count, d, seen[d])
	var cycle := (
		data.cycle_s() * (SHAKEN_CYCLE if a.morale_state() == SimUnit.MoraleState.SHAKEN else 1.0)
	)
	if data.missile_speed_mps > 0.0:  # the gunner tracks the missile till it strikes
		cycle = maxf(cycle, range_m / data.missile_speed_mps)
	w.next_s = world.time_s + cycle
	return w.next_s


# The target [param w] is best against, nearest first; null if none it can reach and hurt.
func _best_target(
	world: SimWorld,
	a: SimUnit,
	w: WeaponData,
	targets: Array[SimUnit],
	seen: Dictionary[SimUnit, Vector2]
) -> SimUnit:
	var armour := w.penetration_mm >= ANTI_ARMOUR_MM
	var best: SimUnit = null
	var best_score := 0
	for d in targets:
		var range_m := a.position_m.distance_to(d.position_m)
		if not w.reaches(range_m):
			continue
		var score := 0
		var vehicles := d.is_vehicle() and VehicleDamage.can_hurt(w, d, range_m)
		var soft := _has_men_on_foot(d)
		if armour:
			score = 3 if vehicles else (1 if soft and w.ammo != Ammo.Type.ATGM else 0)
		else:
			score = 3 if soft else (2 if vehicles else 0)
		if score > best_score:
			if not seen.has(d):
				seen[d] = factors(world, a, d, false)
			if seen[d].x >= world.effects.min_accuracy:
				best = d
				best_score = score
	return best


# Rounds for one shot of [param count] weapons; blanks are not counted.
func _spend(world: SimWorld, a: SimUnit, w: SimWeapon, count: int) -> void:
	if a.miles:
		return
	var before := a.ammo_level(w.data.ammo)
	w.rounds = maxi(0, w.rounds - count * w.data.rounds_per_shot)
	var after := a.ammo_level(w.data.ammo)
	if after != before:
		world.events.ammo_level_changed.emit(a, w.data.ammo, after)


# MILES losses of [param a] that are not in its vehicles put out: soldiers on foot.
static func _men_out(a: SimUnit) -> float:
	var in_vehicles := 0
	for v in a.vehicles:
		if v.miles_out:
			in_vehicles += v.crew + VehicleDamage.riding(a, v)
	return maxf(a.miles_loss - in_vehicles, 0.0)


static func _has_men_on_foot(d: SimUnit) -> bool:
	for t in d.teams:
		if Loadout.exposed(t):
			return true
	return false


# A working vehicle of [param d] that [param w] can hurt, picked at random (a laser looks past
# those MILES has put out); null if none.
static func _vehicle_hit(
	world: SimWorld, w: WeaponData, d: SimUnit, range_m: float, laser: bool
) -> SimVehicle:
	var pen := VehicleDamage.penetration(w, range_m) * (1.0 + VehicleDamage.PENETRATION_SPREAD)
	var can: Array[SimVehicle] = []
	for v in d.vehicles:
		if v.state != SimVehicle.State.DESTROYED and pen > v.data.armour_mm(false, w.penetrator):
			if not (laser and d.miles and v.miles_out):
				can.append(v)
	return can[world.rng.randi() % can.size()] if not can.is_empty() else null

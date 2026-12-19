extends GdUnitTestSuite
## Spotting, direct fire, fire discipline, postures and morale.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()


func test_spotting_range_woods_night_fog_and_smoke() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.infantry(), Vector2(100, 1500))
	var near := fx.add(w, Fixture.infantry(), Vector2(100, 1000), Stance.Side.ENEMY)
	var far := fx.add(w, Fixture.infantry(), Vector2(100, 2000 - 1), Stance.Side.ENEMY)
	assert_bool(w.los.can_see(a, near)).is_true()
	far.position_m = Vector2(1900, 100)
	assert_bool(w.los.can_see(a, far)).is_false()
	var hidden := fx.add(w, Fixture.infantry(), Vector2(300, 300), Stance.Side.ENEMY)
	var watcher := fx.add(w, Fixture.infantry(), Vector2(300, 1100))
	assert_bool(w.los.can_see(watcher, hidden)).is_false()
	w.start_time_of_day_s = 23.0 * 3600.0
	near.position_m = Vector2(100, 900)
	assert_bool(w.los.can_see(a, near)).is_false()
	w.start_time_of_day_s = 12.0 * 3600.0
	w.weather.fog_m = 300.0
	assert_bool(w.los.can_see(a, near)).is_false()
	w.weather.fog_m = 8000.0
	w.add_zone(SimZone.new(SimZone.Kind.SMOKE, Vector2(100, 1200), 75.0, 0, INF))
	assert_bool(w.los.can_see(a, near)).is_false()


func test_contacts_are_reported_and_lost() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.infantry(), Vector2(100, 1900))
	var e := fx.add(w, Fixture.infantry(), Vector2(100, 1400), Stance.Side.ENEMY)
	e.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	a.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var gained: Array[SimUnit] = []
	w.events.contact_gained.connect(func(o: SimUnit, _t: SimUnit) -> void: gained.append(o))
	w.step()
	assert_array(gained).contains_exactly_in_any_order([a, e])
	assert_array(w.spotting.targets_of(a)).contains_exactly([e])
	assert_bool(w.spotting.is_spotted(e)).is_true()
	w.orders.move(e, Vector2(100, 100), PathGrid.Route.ROADS, true)
	Fixture.run(w, 300.0)
	assert_array(w.spotting.targets_of(a)).is_empty()


func test_fire_discipline() -> void:
	var w := fx.world()
	var hold := fx.add(w, Fixture.infantry(), Vector2(100, 1500))
	var ret := fx.add(w, Fixture.infantry(), Vector2(200, 1400))
	var e := fx.add(w, Fixture.infantry(), Vector2(200, 1000), Stance.Side.ENEMY)
	hold.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	ret.combat_mode = Stance.CombatMode.DO_NOT_FIRE_UNLESS_FIRED_UPON
	e.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var shooters: Array[SimUnit] = []
	w.events.unit_fired.connect(
		func(a: SimUnit, _t: SimUnit, _x: Ammo.Type) -> void: shooters.append(a)
	)
	Fixture.run(w, 30.0)
	assert_array(shooters).is_empty()
	e.combat_mode = Stance.CombatMode.OPEN_FIRE
	Fixture.run(w, 30.0)
	assert_array(shooters).contains([e, ret]).not_contains([hold])


func test_direct_fire_uses_ammo_and_hurts() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.infantry(), Vector2(100, 1500))
	var e := fx.add(w, Fixture.infantry(), Vector2(100, 1000), Stance.Side.ENEMY)
	e.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	Fixture.run(w, 60.0)
	assert_int(a.ammo[Ammo.Type.SMALL_ARMS]).is_less(a.template.ammo_caps[Ammo.Type.SMALL_ARMS])
	assert_float(e.strength).is_less(36.0)
	assert_float(e.injured).is_greater(0.0)
	assert_float(e.cohesion).is_less(1.0)
	assert_float(e.morale).is_less(0.9)


func test_out_of_ammo_stops_firing() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.infantry(), Vector2(100, 1500))
	var e := fx.add(w, Fixture.infantry(), Vector2(100, 1000), Stance.Side.ENEMY)
	e.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	a.set_rounds(Ammo.Type.SMALL_ARMS, 0)
	Fixture.run(w, 60.0)
	assert_float(e.strength).is_equal(36.0)


func test_tanks_wreck_vehicles() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.tanks(), Vector2(100, 1500))
	var e := fx.add(w, Fixture.tanks(), Vector2(100, 1000), Stance.Side.ENEMY)
	e.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	Fixture.run(w, 60.0)
	assert_bool(e.vehicles.any(func(v: SimVehicle) -> bool: return v.state != 0)).is_true()
	assert_int(a.ammo[Ammo.Type.TANK_GUN]).is_less(a.template.ammo_caps[Ammo.Type.TANK_GUN])


func test_dug_in_defenders_take_less_damage() -> void:
	var w := fx.world()
	var d := fx.add(w, Fixture.infantry(), Vector2(100, 1000), Stance.Side.ENEMY)
	var a := fx.add(w, Fixture.infantry(), Vector2(100, 1500))
	var open := w.combat.factors(w, a, d)
	w.orders.defend(d)
	Fixture.run(w, CombatSystem.DUG_IN_AFTER_S + 1.0)
	assert_bool(CombatSystem.is_dug_in(d)).is_true()
	assert_float(w.combat.factors(w, a, d).y).is_less(open.y)


func test_recon_sees_further_and_only_returns_fire() -> void:
	var w := fx.world()
	var r := fx.add(w, Fixture.infantry(), Vector2(100, 1500))
	var e := fx.add(w, Fixture.infantry(), Vector2(100, 1000), Stance.Side.ENEMY)
	var normal := w.los.spot_range_m(r, e, 500.0)
	w.orders.recon(r)
	assert_float(w.los.spot_range_m(r, e, 500.0)).is_greater(normal)
	assert_bool(CombatSystem.may_fire_at(w, r, e)).is_false()
	r.fired_on_by[e.id] = w.time_s
	assert_bool(CombatSystem.may_fire_at(w, r, e)).is_true()


func test_shaken_then_broken_unit_refuses_orders_and_falls_back() -> void:
	var w := fx.world()
	var u := fx.add(w, Fixture.infantry(), Vector2(500, 1000))
	var e := fx.add(w, Fixture.infantry(), Vector2(500, 600), Stance.Side.ENEMY)
	e.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	u.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var bands: Array[SimUnit.MoraleState] = []
	w.events.morale_changed.connect(
		func(_u: SimUnit, _p: SimUnit.MoraleState, n: SimUnit.MoraleState) -> void: bands.append(n)
	)
	w.morale.shift(w, u, -0.4)
	assert_array(bands).contains_exactly([SimUnit.MoraleState.SHAKEN])
	w.morale.shift(w, u, -0.3)
	assert_int(u.morale_state()).is_equal(SimUnit.MoraleState.BROKEN)
	assert_int(w.orders.move(u, Vector2(100, 100))).is_equal(SimOrders.Result.BROKEN)
	Fixture.run(w, 30.0)
	assert_float(u.position_m.y).is_greater(1050.0)
	assert_bool(u.surrendered).is_false()


func test_broken_and_weak_in_contact_surrenders() -> void:
	var w := fx.world()
	var u := fx.add(w, Fixture.infantry(), Vector2(500, 1000))
	var e := fx.add(w, Fixture.infantry(), Vector2(500, 600), Stance.Side.ENEMY)
	e.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var gave_up: Array[SimUnit] = []
	w.events.unit_surrendered.connect(func(x: SimUnit) -> void: gave_up.append(x))
	u.strength = 10.0
	u.morale = 0.1
	var e_morale := e.morale
	Fixture.run(w, 1.0)
	assert_array(gave_up).contains_exactly([u])
	assert_bool(u.is_active()).is_false()
	assert_float(e.morale).is_greater(e_morale)
	assert_int(w.orders.hold(u)).is_equal(SimOrders.Result.OUT_OF_ACTION)


func test_rest_out_of_contact_restores_morale() -> void:
	var w := fx.world()
	var u := fx.add(w, Fixture.infantry(), Vector2(500, 1000))
	u.morale = 0.5
	Fixture.run(w, MoraleSystem.REST_AFTER_S + 30.0)
	assert_float(u.morale).is_greater(0.6)
	Fixture.run(w, 300.0)
	assert_float(u.morale).is_equal_approx(0.9, 0.001)


func test_retreat_moves_away_from_the_enemy() -> void:
	var w := fx.world()
	var u := fx.add(w, Fixture.infantry(), Vector2(500, 1000))
	fx.add(w, Fixture.infantry(), Vector2(500, 1800), Stance.Side.ENEMY)
	var p := w.orders.retreat_point(u, 500.0)
	assert_vector(p).is_equal_approx(Vector2(500, 500), Vector2(1, 1))


func _volley(w: SimWorld, a: SimUnit, d: SimUnit) -> void:
	for v in a.vehicles:
		for wp in v.weapons:
			w.combat.shoot(w, a, wp, wp.count, d)
	for t in a.teams:
		for wp in t.weapons:
			w.combat.shoot(w, a, wp, wp.count, d)


func test_rifles_and_machine_guns_do_not_hurt_tanks_or_their_crews() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.infantry(), Vector2(100, 1500))
	var e := fx.add(w, Fixture.tanks(), Vector2(100, 1300), Stance.Side.ENEMY)
	for i in 20:
		_volley(w, a, e)
	assert_float(e.strength).is_equal(16.0)
	assert_bool(e.vehicles.all(func(v: SimVehicle) -> bool: return v.state == 0)).is_true()


func test_scout_cars_do_not_take_on_tanks_from_the_front() -> void:
	var w := fx.world()
	var brdm := fx.add(w, Fixture.carrier("brdm2", 3), Vector2(100, 1500))
	var tanks := fx.add(w, Fixture.tanks(), Vector2(100, 1000), Stance.Side.ENEMY)
	tanks.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var fired := [0]
	w.events.unit_fired.connect(
		func(_a: SimUnit, _t: SimUnit, _x: Ammo.Type) -> void: fired[0] += 1
	)
	Fixture.run(w, 120.0)
	assert_int(fired[0]).is_equal(0)  # a KPVT goes through 20 mm, an M60A3 has 70 at the side
	assert_float(tanks.strength).is_equal(16.0)
	assert_int(brdm.ammo[Ammo.Type.HEAVY_WEAPONS]).is_equal(1500)


func test_a_rocket_goes_through_the_side_not_the_front() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.infantry(), Vector2(100, 1500))
	var tank := fx.add(w, Fixture.tanks(), Vector2(100, 1400), Stance.Side.ENEMY)
	var law := WeaponData.new()  # 150 mm: short of the M60A3's front, through its side
	law.penetrator = WeaponData.Penetrator.HEAT
	law.penetration_mm = 150.0
	tank.facing_rad = Vector2.DOWN.angle()  # towards the shooter: the front, 250 mm
	assert_bool(VehicleDamage.is_front(tank, a.position_m)).is_true()
	for i in 20:
		VehicleDamage.strike(w, a, law, tank, tank.vehicles[0], 100.0)
	assert_int(tank.vehicles[0].state).is_equal(SimVehicle.State.WORKING)
	tank.facing_rad = Vector2.RIGHT.angle()  # side on: 70 mm
	for i in 20:
		if tank.vehicles[0].state != SimVehicle.State.DESTROYED:
			VehicleDamage.strike(w, a, law, tank, tank.vehicles[0], 100.0)
	assert_int(tank.vehicles[0].state).is_equal(SimVehicle.State.DESTROYED)
	assert_int(tank.vehicles[0].crew).is_equal(0)


func test_a_destroyed_carrier_puts_its_riders_on_foot() -> void:
	var w := fx.world()
	var team := UnitTeam.new()
	team.men = 9
	team.rides = "m113a2"
	team.weapons.append(WeaponMount.new("m16a1", 9, 900))
	var u := fx.add(w, Fixture.carrier("m113a2", 1, team), Vector2(100, 1000))
	assert_object(u.teams[0].vehicle).is_same(u.vehicles[0])
	VehicleDamage.destroy(w, u, u.vehicles[0], SimEvents.Cause.DIRECT_FIRE, null)
	assert_object(u.teams[0].vehicle).is_null()
	assert_bool(u.is_vehicle()).is_false()
	assert_float(u.strength).is_less_equal(11.0)
	var crews := u.teams.filter(func(t: SimTeam) -> bool: return t.title.begins_with("Crew"))
	assert_int(crews.size() + u.vehicles[0].crew).is_less_equal(1)


func test_one_hit_kills_no_more_than_a_burst_can() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.infantry(), Vector2(100, 1500))
	var e := fx.add(w, Fixture.infantry(), Vector2(100, 1450), Stance.Side.ENEMY)
	var rifle := a.teams[0].weapons[0]
	rifle.count = 1
	var lost := 0
	for i in 100:
		lost += w.combat.shoot(w, a, rifle, 1, e)
	assert_int(lost).is_less(60)  # 0.4 men a hit at best, not the old one man a shot
	assert_int(lost).is_greater(5)


func test_a_shot_spends_the_weapons_burst() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.infantry(), Vector2(100, 1500))
	var e := fx.add(w, Fixture.infantry(), Vector2(100, 1300), Stance.Side.ENEMY)
	var mg := a.teams[0].weapons[1]
	var before: int = a.ammo[Ammo.Type.SMALL_ARMS]
	w.combat.shoot(w, a, mg, 1, e)
	assert_int(a.ammo[Ammo.Type.SMALL_ARMS]).is_equal(before - mg.data.rounds_per_shot)


func test_tanks_use_the_coax_on_infantry_and_the_gun_on_vehicles() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.tanks(), Vector2(100, 1500))
	fx.add(w, Fixture.infantry(), Vector2(100, 1300), Stance.Side.ENEMY)
	var tank := fx.add(w, Fixture.tanks(), Vector2(150, 1100), Stance.Side.ENEMY)
	var aims: Dictionary[String, SimUnit] = {}
	w.events.unit_fired.connect(
		func(s: SimUnit, t: SimUnit, x: Ammo.Type) -> void:
			if s == a:
				aims[Ammo.type_name(x)] = t
	)
	w.step()
	w.combat.fire_ready(w, a)  # lays every weapon on its target
	w.time_s += 10.0
	w.combat.fire_ready(w, a)
	assert_object(aims.get("TANK_GUN")).is_same(tank)
	assert_str(aims.get("SMALL_ARMS").template.id).is_equal("inf")


func test_weapons_fire_only_within_their_own_range() -> void:
	var w := fx.world()
	var team := UnitTeam.new()
	team.weapons.append(WeaponMount.new("m72_law", 4, 4))
	var t := Fixture.carrier("m901_itv", 1, team)
	var a := fx.add(w, t, Vector2(100, 1500))
	var far := fx.add(w, Fixture.tanks(), Vector2(100, 500), Stance.Side.ENEMY)
	far.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	w.step()
	w.combat.fire_ready(w, a)  # aims
	w.time_s += 10.0
	w.combat.fire_ready(w, a)
	assert_int(a.ammo[Ammo.Type.ATGM]).is_equal(11)
	assert_int(a.ammo[Ammo.Type.AT_ROCKET]).is_equal(4)  # 1 km is beyond a LAW


func test_miles_hits_count_only_between_miles_units_and_hurt_nobody() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.tanks(), Vector2(100, 1500))
	var d := fx.add(w, Fixture.infantry(), Vector2(100, 1300), Stance.Side.ENEMY)
	var live := fx.add(w, Fixture.infantry(), Vector2(150, 1300), Stance.Side.ENEMY)
	a.miles = true
	d.miles = true
	var killed: Array[SimUnit] = []
	w.events.miles_killed.connect(func(u: SimUnit, _s: SimUnit) -> void: killed.append(u))
	assert_int(Casualties.apply(w, live, 5, SimEvents.Cause.DIRECT_FIRE, a)).is_equal(0)
	assert_float(live.strength).is_equal(36.0)
	var full: int = a.ammo[Ammo.Type.TANK_GUN]
	for i in 400:
		if not d.is_active():
			break
		_volley(w, a, d)
	assert_bool(d.miles_out()).is_true()
	assert_bool(d.is_active()).is_false()
	assert_float(d.strength).is_equal(36.0)
	assert_int(a.ammo[Ammo.Type.TANK_GUN]).is_equal(full)
	assert_array(killed).contains_exactly([d])
	assert_int(Casualties.apply(w, d, 3, SimEvents.Cause.DIRECT_FIRE, a)).is_equal(0)
	var tiger := fx.add(w, Fixture.tanks(), Vector2(150, 1500))  # live rounds still hit it
	assert_int(Casualties.apply(w, d, 3, SimEvents.Cause.DIRECT_FIRE, tiger)).is_equal(3)
	d.strength = 36.0
	d.miles_loss = 0.0  # the umpire's reset
	assert_bool(d.is_active()).is_true()
	a.miles = false  # live rounds hurt units with MILES too
	assert_int(Casualties.apply(w, d, 5, SimEvents.Cause.DIRECT_FIRE, a)).is_equal(5)
	assert_float(d.strength).is_equal(31.0)

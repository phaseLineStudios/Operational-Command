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
	assert_int(a.ammo[Ammo.Type.SMALL_ARMS]).is_less(900)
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
	assert_float(e.equipment).is_less(0.9)
	assert_int(a.ammo[Ammo.Type.TANK_GUN]).is_less(160)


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


func test_rifles_do_not_wreck_tanks() -> void:
	var w := fx.world()
	var t := Fixture.infantry()
	t.equipment.append(
		EquipmentItem.new("M72", EquipmentItem.Category.WEAPON, 3, Ammo.Type.AT_ROCKET)
	)
	t.ammo_caps[Ammo.Type.AT_ROCKET] = 6
	var a := fx.add(w, t, Vector2(100, 1500))
	a.set_rounds(Ammo.Type.AT_ROCKET, 0)
	var e := fx.add(w, Fixture.tanks(), Vector2(100, 1000), Stance.Side.ENEMY)
	e.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	for i in 10:
		w.combat.fire(w, a, e)
	# Only the casualty share of equipment loss, no armour damage on top.
	var lost := 16.0 - e.strength
	assert_float(e.equipment).is_equal_approx(1.0 - Casualties.EQUIPMENT_PER_LOSS * lost, 0.0001)


func test_a_shot_spends_every_weapons_burst() -> void:
	var w := fx.world()
	var t := Fixture.infantry()
	var mg := EquipmentItem.new("M60", EquipmentItem.Category.WEAPON, 1, Ammo.Type.SMALL_ARMS)
	mg.burst = 20
	t.equipment.append(mg)
	var a := fx.add(w, t, Vector2(100, 1500))
	var tank := fx.add(w, Fixture.tanks(), Vector2(150, 1500))
	var e := fx.add(w, Fixture.infantry(), Vector2(100, 1300), Stance.Side.ENEMY)
	w.combat.fire(w, a, e)
	assert_int(a.ammo[Ammo.Type.SMALL_ARMS]).is_equal(900 - (9 * 5 + 20))  # rifles 5, MG 20
	w.combat.fire(w, tank, e)
	assert_int(tank.ammo[Ammo.Type.TANK_GUN]).is_equal(160 - 4)  # one round per gun


func test_tanks_use_the_coax_on_infantry_and_the_gun_on_vehicles() -> void:
	var w := fx.world()
	var t := Fixture.tanks()
	t.equipment.append(
		EquipmentItem.new("coax", EquipmentItem.Category.WEAPON, 4, Ammo.Type.SMALL_ARMS)
	)
	t.ammo_caps[Ammo.Type.SMALL_ARMS] = 5000
	var a := fx.add(w, t, Vector2(100, 1500))
	var inf := fx.add(w, Fixture.infantry(), Vector2(100, 1300), Stance.Side.ENEMY)
	var tank := fx.add(w, Fixture.tanks(), Vector2(150, 1300), Stance.Side.ENEMY)
	w.combat.fire(w, a, inf)
	assert_int(a.ammo[Ammo.Type.TANK_GUN]).is_equal(160)
	assert_int(a.ammo[Ammo.Type.SMALL_ARMS]).is_equal(5000 - 4 * 5)
	w.combat.fire(w, a, tank)
	assert_int(a.ammo[Ammo.Type.TANK_GUN]).is_equal(160 - 4)


func test_weapons_fire_only_within_their_own_range() -> void:
	var w := fx.world()
	var t := Fixture.infantry()
	t.equipment.clear()
	var tow := EquipmentItem.new("TOW", EquipmentItem.Category.WEAPON, 2, Ammo.Type.ATGM)
	tow.range_m = 3750.0
	var law := EquipmentItem.new("LAW", EquipmentItem.Category.WEAPON, 8, Ammo.Type.AT_ROCKET)
	law.range_m = 200.0
	t.equipment.append_array([tow, law])
	t.ammo_caps = {Ammo.Type.ATGM: 12, Ammo.Type.AT_ROCKET: 8}
	t.range_m = 3750.0
	var a := fx.add(w, t, Vector2(100, 1500))
	var far := fx.add(w, Fixture.tanks(), Vector2(100, 500), Stance.Side.ENEMY)
	w.combat.fire(w, a, far)
	assert_int(a.ammo[Ammo.Type.ATGM]).is_equal(10)
	a.set_rounds(Ammo.Type.ATGM, 0)
	w.combat.fire(w, a, far)
	assert_int(a.ammo[Ammo.Type.AT_ROCKET]).is_equal(8)  # 1 km is beyond a LAW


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
	for i in 400:
		if not d.is_active():
			break
		w.combat.fire(w, a, d)
	assert_bool(d.miles_out()).is_true()
	assert_bool(d.is_active()).is_false()
	assert_float(d.strength).is_equal(36.0)
	assert_float(d.equipment).is_equal(1.0)
	assert_int(a.ammo[Ammo.Type.TANK_GUN]).is_equal(160)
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

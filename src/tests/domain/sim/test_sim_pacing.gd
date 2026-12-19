extends GdUnitTestSuite
## How fast fights go: MILES kills count once, weapons take time to aim, scouts halt and pull
## back, and a unit sent home leaves the fight.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()


func test_a_miles_kill_counts_each_vehicle_once() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.tanks(), Vector2(100, 1500))
	var d := fx.add(w, Fixture.tanks(), Vector2(100, 1000), Stance.Side.ENEMY)
	a.miles = true
	d.miles = true
	var crew := d.vehicles[0].crew
	for i in 200:
		if d.miles_out():
			break
		for v in a.vehicles:
			for wp in v.weapons:
				w.combat.shoot(w, a, wp, wp.count, d)
		var out := d.vehicles.filter(func(v: SimVehicle) -> bool: return v.miles_out).size()
		var counted: float = out * crew
		assert_float(d.miles_loss).is_equal(counted)
	assert_bool(d.miles_out()).is_true()
	d.reset_miles()
	assert_bool(d.is_active()).is_true()
	assert_bool(d.vehicles.any(func(v: SimVehicle) -> bool: return v.miles_out)).is_false()


func test_weapons_aim_before_their_first_shot() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.tanks(), Vector2(100, 1800))
	var d := fx.add(w, Fixture.tanks(), Vector2(100, 1000), Stance.Side.ENEMY)
	d.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var seen_s := [-1.0]
	var shot_s := [-1.0]
	w.events.contact_gained.connect(
		func(o: SimUnit, _t: SimUnit) -> void:
			if o == a and seen_s[0] < 0.0:
				seen_s[0] = w.time_s
	)
	w.events.unit_fired.connect(
		func(_s: SimUnit, _t: SimUnit, _ammo: Ammo.Type) -> void:
			if shot_s[0] < 0.0:
				shot_s[0] = w.time_s
	)
	Fixture.run(w, 20.0)
	assert_float(seen_s[0]).is_greater_equal(0.0)
	var aim: float = CombatSystem.AIM_S[WeaponData.FireControl.COMPUTED]
	assert_float(shot_s[0] - seen_s[0]).is_greater_equal(aim - SimWorld.TICK_S)


func test_scouts_halt_on_contact_and_pull_back_when_shot_at() -> void:
	var w := fx.world()
	var scouts := fx.add(w, Fixture.infantry(), Vector2(100, 1900))
	var e := fx.add(w, Fixture.infantry(), Vector2(100, 1300), Stance.Side.ENEMY)
	e.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	w.orders.recon(scouts, Vector2(100, 200), PathGrid.Route.SHORTEST, true)
	for i in 600:
		w.step()
		if w.spotting.sees(scouts, e):
			break
	w.step()
	assert_bool(scouts.is_moving()).is_false()
	assert_int(scouts.posture).is_equal(SimUnit.Posture.RECON)
	var halted := scouts.position_m
	w.orders.recon(scouts, Vector2(100, 200), PathGrid.Route.SHORTEST, true)
	Fixture.run(w, 2.0)
	assert_bool(scouts.is_moving()).is_true()  # a new order sends them on past a known enemy
	scouts.shot_at_s = w.time_s
	w.step()
	assert_bool(scouts.mover.withdrawing).is_true()
	assert_int(scouts.posture).is_equal(SimUnit.Posture.RECON)
	Fixture.run(w, 10.0)
	assert_float(scouts.position_m.distance_to(e.position_m)).is_greater(
		halted.distance_to(e.position_m)
	)


func test_a_unit_sent_home_leaves_the_fight() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.infantry(), Vector2(100, 1800))
	var e := fx.add(w, Fixture.infantry(), Vector2(100, 1400), Stance.Side.ENEMY)
	a.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	e.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	Fixture.run(w, 2.0)
	assert_bool(w.spotting.sees(a, e)).is_true()
	var lost: Array[SimUnit] = []
	w.events.contact_lost.connect(func(_o: SimUnit, t: SimUnit) -> void: lost.append(t))
	assert_bool(w.withdraw(e)).is_true()
	assert_bool(w.spotting.sees(a, e)).is_false()
	assert_array(lost).contains([e])
	assert_bool(e in w.units).is_false()
	Fixture.run(w, 2.0)
	assert_array(w.spotting.targets_of(a)).is_empty()
	assert_bool(w.withdraw(e)).is_false()
	assert_bool(w.join(e.id)).is_true()

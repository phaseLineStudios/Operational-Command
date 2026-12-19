extends GdUnitTestSuite
## Movement, halts, fuel and environmental hazards.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()


func test_crosses_the_bridge_and_arrives() -> void:
	var w := fx.world()
	var u := fx.add(w, Fixture.infantry(), Vector2(500, 1000))
	var arrived: Array[SimUnit] = []
	w.events.move_arrived.connect(func(x: SimUnit) -> void: arrived.append(x))
	assert_int(w.orders.move(u, Vector2(1500, 900))).is_equal(SimOrders.Result.OK)
	assert_float(u.mover.eta_s).is_between(150.0, 600.0)
	Fixture.run(w, 600.0)
	assert_array(arrived).contains([u])
	assert_vector(u.position_m).is_equal_approx(Vector2(1500, 900), Vector2(1, 1))
	assert_int(u.mover.state).is_equal(UnitMover.State.ARRIVED)


func test_no_path_keeps_the_old_order() -> void:
	var w := fx.world()
	w.terrain_data.lines.clear()
	w.terrain_changed()
	var u := fx.add(w, Fixture.infantry(), Vector2(500, 1000))
	assert_int(w.orders.move(u, Vector2(1500, 1000))).is_equal(SimOrders.Result.NO_PATH)
	assert_int(u.mover.state).is_equal(UnitMover.State.IDLE)


func test_direct_move_stops_at_the_water() -> void:
	var w := fx.world()
	var u := fx.add(w, Fixture.infantry(), Vector2(500, 500))
	w.orders.move(u, Vector2(1500, 500), PathGrid.Route.ROADS, true)
	Fixture.run(w, 300.0)
	assert_int(u.mover.state).is_equal(UnitMover.State.BLOCKED)
	assert_float(u.position_m.x).is_between(850.0, 900.0)


func test_halts_under_fire_unless_attacking() -> void:
	var w := fx.world()
	var a := fx.add(w, Fixture.infantry(), Vector2(200, 1500))
	var b := fx.add(w, Fixture.infantry(), Vector2(200, 1500))
	w.orders.move(a, Vector2(800, 1500))
	w.orders.attack(b, Vector2(800, 1500))
	Fixture.run(w, 1.0)
	a.last_hit_s = w.time_s
	b.last_hit_s = w.time_s
	var a_x := a.position_m.x
	Fixture.run(w, 5.0)
	assert_int(a.mover.state).is_equal(UnitMover.State.PAUSED)
	assert_float(a.position_m.x).is_equal(a_x)
	assert_float(b.position_m.x).is_greater(a_x + 10.0)
	Fixture.run(w, 10.0)
	assert_int(a.mover.state).is_equal(UnitMover.State.MOVING)


func test_vehicles_burn_fuel_and_stop_when_empty() -> void:
	var w := fx.world()
	var tank := fx.add(w, Fixture.tanks(), Vector2(100, 1500))
	var inf := fx.add(w, Fixture.infantry(), Vector2(100, 1600))
	tank.fuel = 0.1
	var levels: Array[SimUnit.Level] = []
	w.events.fuel_level_changed.connect(
		func(_u: SimUnit, l: SimUnit.Level) -> void: levels.append(l)
	)
	w.orders.move(tank, Vector2(500, 1500))
	w.orders.move(inf, Vector2(500, 1600))
	Fixture.run(w, 120.0)
	assert_float(tank.fuel).is_equal(0.0)
	assert_array(levels).contains([SimUnit.Level.EMPTY])
	assert_int(tank.mover.state).is_equal(UnitMover.State.PAUSED)
	assert_float(tank.position_m.x).is_between(140.0, 160.0)
	assert_float(inf.fuel).is_equal(SimUnit.FUEL_CAPACITY)
	assert_int(inf.mover.state).is_equal(UnitMover.State.ARRIVED)


func test_get_lost_at_night_in_fog_and_recover() -> void:
	var w := fx.world()
	w.start_time_of_day_s = 1.0 * 3600.0
	w.weather.fog_m = 300.0
	var changes: Array[SimUnit.Hazard] = []
	w.events.hazard_changed.connect(
		func(_u: SimUnit, _p: SimUnit.Hazard, n: SimUnit.Hazard) -> void: changes.append(n)
	)
	for i in 10:
		var u := fx.add(w, Fixture.infantry(), Vector2(100, 1100 + i * 80))
		w.orders.move(u, Vector2(800, 1100 + i * 80))
	Fixture.run(w, 300.0)
	assert_array(changes).contains([SimUnit.Hazard.LOST, SimUnit.Hazard.NONE])


func test_clear_day_no_one_gets_lost() -> void:
	var w := fx.world()
	var u := fx.add(w, Fixture.infantry(), Vector2(100, 1500))
	w.orders.move(u, Vector2(800, 1500))
	Fixture.run(w, 200.0)
	assert_int(u.hazard).is_equal(SimUnit.Hazard.NONE)


func test_wheels_bog_down_in_woods() -> void:
	var w := fx.world(3)
	var t := Fixture.supply()
	var bogged: Array[SimUnit] = []
	w.events.hazard_changed.connect(
		func(u: SimUnit, _p: SimUnit.Hazard, n: SimUnit.Hazard) -> void:
			if n == SimUnit.Hazard.BOGGED:
				bogged.append(u)
	)
	for i in 20:
		var u := fx.add(w, t, Vector2(210 + i * 9, 210))
		w.orders.move(u, Vector2(210 + i * 9, 390), PathGrid.Route.ROADS, true)
	Fixture.run(w, 60.0)
	assert_array(bogged).is_not_empty()


func _mech() -> UnitData:
	var team := UnitTeam.new()
	team.men = 9
	team.rides = "m113a2"
	team.weapons.append(WeaponMount.new("m16a1", 8, 800))
	return Fixture.carrier("m113a2", 1, team)


func test_troops_get_out_to_defend_and_back_in_to_move() -> void:
	var w := fx.world()
	var u := fx.add(w, _mech(), Vector2(500, 1000))
	assert_float(u.speed_kph()).is_equal(40.0)
	w.orders.defend(u)
	w.step()
	assert_object(u.teams[0].vehicle).is_null()
	assert_float(u.speed_kph()).is_equal(UnitData.FOOT_KPH)
	w.orders.move(u, Vector2(900, 1000))
	w.step()
	assert_object(u.teams[0].vehicle).is_same(u.vehicles[0])
	assert_float(u.speed_kph()).is_equal(40.0)


func test_ordered_out_troops_walk_and_a_unit_without_a_driving_vehicle_walks() -> void:
	var w := fx.world()
	var u := fx.add(w, _mech(), Vector2(500, 1000))
	w.orders.dismount(u)
	w.orders.move(u, Vector2(900, 1000))
	w.step()
	assert_object(u.teams[0].vehicle).is_null()  # out until "mount up", moving or not
	assert_float(u.speed_kph()).is_equal(UnitData.FOOT_KPH)
	w.orders.defend(u)
	w.orders.mount(u)
	w.step()
	assert_object(u.teams[0].vehicle).is_same(u.vehicles[0])  # in while it waits to move
	assert_float(u.speed_kph()).is_equal(40.0)
	w.orders.move(u, Vector2(500, 1000))
	assert_int(u.mounting).is_equal(SimUnit.Mounting.AUTO)
	u.vehicles[0].state = SimVehicle.State.IMMOBILISED
	assert_int(u.mobility()).is_equal(Mobility.Profile.FOOT)
	assert_bool(u.uses_fuel()).is_false()
	w.orders.move(u, Vector2(900, 1000))
	w.step()
	assert_object(u.teams[0].vehicle).is_null()  # no room anywhere: they walk
	assert_float(u.speed_kph()).is_equal(UnitData.FOOT_KPH)

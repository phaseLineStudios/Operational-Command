extends GdUnitTestSuite
## Artillery, resupply and engineers.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()


func test_he_mission_sequence_damage_and_report() -> void:
	var w := fx.world()
	var guns := fx.add(w, Fixture.mortar(), Vector2(100, 1900))
	var observer := fx.add(w, Fixture.infantry(), Vector2(500, 1500))
	observer.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var target := fx.add(w, Fixture.infantry(), Vector2(500, 1000), Stance.Side.ENEMY)
	target.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var log: Array[String] = []
	w.events.fire_mission_confirmed.connect(func(_m: FireMission) -> void: log.append("confirmed"))
	w.events.rounds_splash.connect(func(_m: FireMission) -> void: log.append("splash"))
	var reports: Array[SimUnit] = []
	w.events.damage_assessed.connect(func(o: SimUnit, _m: FireMission) -> void: reports.append(o))
	var r := w.orders.fire(guns, target.position_m, SimOrders.FireKind.HE, 10)
	assert_int(r).is_equal(SimOrders.Result.OK)
	assert_int(guns.ammo[Ammo.Type.MORTAR_AP]).is_equal(20)
	Fixture.run(w, 60.0)
	assert_array(log).contains_exactly(["confirmed", "splash"])
	assert_float(target.strength).is_less(36.0)
	assert_array(reports).contains_exactly([observer])
	assert_array(w.artillery.missions).is_empty()


func test_fire_refusals() -> void:
	var w := fx.world()
	var guns := fx.add(w, Fixture.mortar(), Vector2(100, 1900))
	var inf := fx.add(w, Fixture.infantry(), Vector2(500, 1500))
	assert_int(w.orders.fire(inf, Vector2.ZERO, SimOrders.FireKind.HE)).is_equal(
		SimOrders.Result.NOT_ARTILLERY
	)
	assert_int(w.orders.fire(guns, Vector2.ZERO, SimOrders.FireKind.HE, 31)).is_equal(
		SimOrders.Result.NO_AMMO
	)
	guns.set_rounds(Ammo.Type.MORTAR_ILLUM, 0)
	assert_int(SimOrders.pick_indirect(guns, SimOrders.FireKind.ILLUM)).is_equal(
		Ammo.Type.MORTAR_AP
	)


func test_smoke_screens_and_illumination_lights() -> void:
	var w := fx.world()
	w.start_time_of_day_s = 23.0 * 3600.0
	var guns := fx.add(w, Fixture.mortar(), Vector2(100, 1900))
	w.orders.fire(guns, Vector2(500, 1000), SimOrders.FireKind.SMOKE, 2)
	w.orders.fire(guns, Vector2(1500, 1000), SimOrders.FireKind.ILLUM, 1)
	Fixture.run(w, 40.0)
	assert_int(w.zones_of(SimZone.Kind.SMOKE).size()).is_equal(2)
	assert_int(w.zones_of(SimZone.Kind.ILLUMINATION).size()).is_equal(1)
	var lit := w.zones_of(SimZone.Kind.ILLUMINATION)[0]
	assert_float(w.light_at(lit.centre_m)).is_equal(1.0)
	Fixture.run(w, ArtillerySystem.SMOKE_S + 10.0)
	assert_array(w.zones).is_empty()


func test_resupply_ammo_and_fuel_from_own_stock() -> void:
	var w := fx.world()
	var t := Fixture.supply()
	var truck := fx.add(w, t, Vector2(500, 1500))
	var inf := fx.add(w, Fixture.infantry(), Vector2(510, 1500))
	var tank := fx.add(w, Fixture.tanks(), Vector2(490, 1500))
	inf.set_rounds(Ammo.Type.SMALL_ARMS, 5160)  # 40 short of 5200
	tank.fuel = 40.0
	Fixture.run(w, 10.0)
	assert_int(inf.ammo[Ammo.Type.SMALL_ARMS]).is_equal(5200)
	assert_float(tank.fuel).is_equal_approx(SimUnit.FUEL_CAPACITY, 0.1)
	assert_float(truck.stock["equipment"]).is_equal(460.0)
	assert_float(t.throughput["equipment"]).is_equal(500.0)
	assert_float(t.throughput["fuel"]).is_equal(500.0)
	assert_array(w.supply.links).is_empty()


func test_no_resupply_while_moving_or_out_of_reach() -> void:
	var w := fx.world()
	fx.add(w, Fixture.supply(), Vector2(500, 1500))
	var far := fx.add(w, Fixture.infantry(), Vector2(600, 1500))
	far.set_rounds(Ammo.Type.SMALL_ARMS, 100)
	Fixture.run(w, 10.0)
	assert_int(far.ammo[Ammo.Type.SMALL_ARMS]).is_equal(100)


func test_demolition_cuts_the_crossing_and_bridging_restores_one() -> void:
	var w := fx.world()
	var engr := fx.add(w, Fixture.engineers(), Vector2(800, 1000))
	var other := fx.add(w, Fixture.infantry(), Vector2(500, 1200))
	assert_int(w.orders.engineer(engr, EngineerTask.Kind.DEMOLITION, Vector2(860, 1000))).is_equal(
		SimOrders.Result.OK
	)
	Fixture.run(w, 60.0)
	assert_int(w.orders.move(other, Vector2(1500, 1200))).is_equal(SimOrders.Result.NO_PATH)
	assert_int(w.orders.engineer(engr, EngineerTask.Kind.BRIDGE, Vector2(880, 600))).is_equal(
		SimOrders.Result.OK
	)
	var done: Array[bool] = []
	w.events.engineer_task_completed.connect(
		func(t: EngineerTask) -> void: done.append(t.succeeded)
	)
	Fixture.run(w, 180.0)
	assert_array(done).contains_exactly([true])
	assert_int(w.orders.move(other, Vector2(1500, 1200))).is_equal(SimOrders.Result.OK)
	assert_int(engr.ammo[Ammo.Type.ENGINEER_BRIDGE]).is_equal(1)


func test_a_road_finds_its_crossing_of_the_river() -> void:
	var w := fx.world()
	var road := PackedVector2Array([Vector2(700, 600), Vector2(1300, 600)])
	var spans := w.terrain.water_crossings(road)
	assert_int(spans.size()).is_equal(1)
	# the river runs x 900-1100: 200 to 400 m along the road, onto both banks
	assert_float(spans[0].x).is_between(190.0, 200.0)
	assert_float(spans[0].y).is_between(400.0, 410.0)
	(
		assert_array(
			w.terrain.water_crossings(PackedVector2Array([Vector2(100, 100), Vector2(800, 100)]))
		)
		. is_empty()
	)


func test_blowing_a_road_bridge_cuts_only_the_crossing() -> void:
	var w := fx.world()
	var road := TerrainLine.new()
	road.id = 7
	road.brush_id = "road"
	road.points = PackedVector2Array([Vector2(700, 600), Vector2(1300, 600)])
	w.terrain_data.lines.append(road)
	w.terrain_changed()
	var engr := fx.add(w, Fixture.engineers(), Vector2(860, 600))
	w.orders.engineer(engr, EngineerTask.Kind.DEMOLITION, Vector2(880, 600))
	Fixture.run(w, EngineerSystem.DEMOLITION_S + 5.0)
	var roads := w.terrain_data.lines.filter(
		func(l: TerrainLine) -> bool: return l.brush_id == "road"
	)
	assert_int(roads.size()).is_equal(2)  # both banks keep their road
	var west: TerrainLine = roads[0]
	var east: TerrainLine = roads[1]
	assert_float(west.points[0].x).is_equal_approx(700.0, 0.1)
	assert_float(west.points[-1].x).is_less(900.0)
	assert_float(east.points[0].x).is_greater(1100.0)
	assert_float(east.points[-1].x).is_equal_approx(1300.0, 0.1)
	assert_int(w.terrain.water_crossings(west.points).size()).is_equal(0)
	# the built bridge 400 m along the river stands
	(
		assert_bool(
			w.terrain_data.lines.any(func(l: TerrainLine) -> bool: return l.brush_id == "bridge")
		)
		. is_true()
	)


func test_bridge_span_crosses_the_river() -> void:
	var w := fx.world()
	var span := EngineerSystem.bridge_span(w, Vector2(860, 400))
	assert_int(span.size()).is_equal(2)
	assert_float(span[0].x).is_less(900.0)
	assert_float(span[1].x).is_greater(1100.0)
	assert_array(EngineerSystem.bridge_span(w, Vector2(300, 1500))).is_empty()


func test_minefield_hits_enemies_and_own_units_route_around() -> void:
	var w := fx.world()
	var engr := fx.add(w, Fixture.engineers(), Vector2(500, 1500))
	w.orders.engineer(engr, EngineerTask.Kind.MINE, Vector2(500, 1500))
	Fixture.run(w, EngineerSystem.MINE_S + 1.0)
	assert_int(w.zones_of(SimZone.Kind.MINEFIELD).size()).is_equal(1)
	var friend := fx.add(w, Fixture.infantry(), Vector2(500, 1300))
	w.orders.move(friend, Vector2(500, 1700))
	for p in friend.mover.path:
		assert_float(p.distance_to(Vector2(500, 1500))).is_greater(40.0)
	var hits: Array[SimEvents.Cause] = []
	w.events.unit_damaged.connect(
		func(_u: SimUnit, _n: int, c: SimEvents.Cause, _s: SimUnit) -> void: hits.append(c)
	)
	for i in 5:
		var e := fx.add(w, Fixture.infantry(), Vector2(470 + i * 15, 1400), Stance.Side.ENEMY)
		e.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
		w.orders.move(e, Vector2(470 + i * 15, 1600), PathGrid.Route.ROADS, true)
	engr.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	friend.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	Fixture.run(w, 60.0)
	assert_array(hits).contains([SimEvents.Cause.MINE])


func test_engineer_refusals() -> void:
	var w := fx.world()
	var inf := fx.add(w, Fixture.infantry(), Vector2(500, 1500))
	var engr := fx.add(w, Fixture.engineers(), Vector2(500, 1500))
	assert_int(w.orders.engineer(inf, EngineerTask.Kind.MINE, Vector2.ZERO)).is_equal(
		SimOrders.Result.NOT_ENGINEER
	)
	engr.set_rounds(Ammo.Type.ENGINEER_MINE, 0)
	assert_int(w.orders.engineer(engr, EngineerTask.Kind.MINE, Vector2.ZERO)).is_equal(
		SimOrders.Result.NO_AMMO
	)


func test_bridge_ordered_mid_river_is_built_from_the_bank() -> void:
	var w := fx.world()
	var engr := fx.add(w, Fixture.engineers(), Vector2(700, 400))
	var done: Array[bool] = []
	w.events.engineer_task_completed.connect(
		func(t: EngineerTask) -> void: done.append(t.succeeded)
	)
	w.orders.engineer(engr, EngineerTask.Kind.BRIDGE, Vector2(1000, 400))
	Fixture.run(w, 600.0)
	assert_array(done).contains_exactly([true])


func test_refused_engineer_order_keeps_its_stores() -> void:
	var w := fx.world()
	w.terrain_data.lines.clear()
	w.terrain_changed()
	var engr := fx.add(w, Fixture.engineers(), Vector2(500, 1000))
	var r := w.orders.engineer(engr, EngineerTask.Kind.MINE, Vector2(1500, 1000))
	assert_int(r).is_equal(SimOrders.Result.NO_PATH)
	assert_int(engr.ammo[Ammo.Type.ENGINEER_MINE]).is_equal(2)
	assert_array(w.engineers.tasks).is_empty()


func test_destroyed_guns_stop_firing() -> void:
	var w := fx.world()
	var guns := fx.add(w, Fixture.mortar(), Vector2(100, 1900))
	var shots: Array[int] = []
	w.events.rounds_shot.connect(func(_m: FireMission, i: int) -> void: shots.append(i))
	w.orders.fire(guns, Vector2(1500, 300), SimOrders.FireKind.HE, 10)
	Fixture.run(w, 1.0)
	guns.strength = 0.0
	Fixture.run(w, 60.0)
	assert_array(shots).is_empty()
	assert_array(w.artillery.missions).is_empty()


func test_resupply_moves_ammunition_by_weight_and_type() -> void:
	var w := fx.world()
	var t := Fixture.supply()
	t.throughput = {"TANK_GUN": 100.0, "SMALL_ARMS": 5000.0}
	t.supply_transfer_rate = 20.0  # kg per second; a 105 mm round is 20 kg
	var truck := fx.add(w, t, Vector2(500, 1500))
	var tank := fx.add(w, Fixture.tanks(), Vector2(490, 1500))
	tank.set_rounds(Ammo.Type.TANK_GUN, 120)
	Fixture.run(w, 10.0)
	assert_int(tank.ammo[Ammo.Type.TANK_GUN]).is_between(129, 130)
	assert_float(truck.stock["SMALL_ARMS"]).is_equal(5000.0)  # not given as tank rounds
	truck.stock["TANK_GUN"] = 0.0
	Fixture.run(w, 10.0)
	assert_int(tank.ammo[Ammo.Type.TANK_GUN]).is_between(129, 130)
	assert_array(w.supply.links).is_empty()  # nothing left it needs: the transfer ends


func test_engineers_get_a_bridge_back_and_resupply_ends() -> void:
	var w := fx.world()
	var t := Fixture.supply()
	t.supply_transfer_rate = 1000.0  # kg per second: a 13 t bridge takes 13 s
	fx.add(w, t, Vector2(500, 1500))
	var engr := fx.add(w, Fixture.engineers(), Vector2(510, 1500))
	engr.set_rounds(Ammo.Type.ENGINEER_BRIDGE, 1)
	var done: Array[SimUnit] = []
	w.events.resupply_finished.connect(
		func(_s: SimUnit, r: SimUnit, _f: bool) -> void: done.append(r)
	)
	Fixture.run(w, 20.0)
	assert_int(engr.ammo[Ammo.Type.ENGINEER_BRIDGE]).is_equal(2)
	assert_array(done).contains([engr])
	assert_array(w.supply.links).is_empty()


func test_a_script_can_blow_a_bridge() -> void:
	var w := fx.world()
	var other := fx.add(w, Fixture.infantry(), Vector2(500, 1200))
	assert_bool(EngineerSystem.destroy_bridges(w, Vector2(500, 500))).is_false()
	assert_bool(EngineerSystem.destroy_bridges(w, Vector2(860, 1000))).is_true()
	assert_int(w.orders.move(other, Vector2(1500, 1200))).is_equal(SimOrders.Result.NO_PATH)


func test_shells_hurt_soldiers_on_foot_not_tanks_or_men_inside_them() -> void:
	var w := fx.world()
	var guns := fx.add(w, Fixture.mortar(), Vector2(100, 100))
	var inf := fx.add(w, Fixture.infantry(), Vector2(1000, 1000), Stance.Side.ENEMY)
	var tanks := fx.add(w, Fixture.tanks(), Vector2(1010, 1000), Stance.Side.ENEMY)
	for i in 20:
		VehicleDamage.blast(w, tanks, 1.0, SimEvents.Cause.ARTILLERY, guns)
	assert_float(tanks.strength).is_greater(12.0)  # a direct hit on top armour now and then
	(
		assert_bool(w.artillery.request(w, guns, Vector2(1000, 1000), Ammo.Type.MORTAR_AP, 10))
		. is_true()
	)
	Fixture.run(w, 120.0)
	assert_float(inf.strength).is_less(36.0)


func test_shells_wreck_trucks() -> void:
	var w := fx.world()
	var guns := fx.add(w, Fixture.mortar(), Vector2(100, 100))
	var trucks := fx.add(w, Fixture.carrier("m548", 4), Vector2(1000, 1000), Stance.Side.ENEMY)
	for i in 10:
		VehicleDamage.blast(w, trucks, 1.0, SimEvents.Cause.ARTILLERY, guns)
	assert_bool(trucks.vehicles.any(func(v: SimVehicle) -> bool: return v.state != 0)).is_true()


func test_a_mine_stops_a_vehicle_and_the_unit_leaves_it_behind() -> void:
	var w := fx.world()
	var team := UnitTeam.new()
	team.men = 9
	team.rides = "m113a2"
	team.weapons.append(WeaponMount.new("m16a1", 9, 900))
	var hit := fx.add(w, Fixture.carrier("m113a2", 1, team), Vector2(500, 500))
	VehicleDamage.mine(w, hit)
	assert_int(hit.vehicles[0].state).is_not_equal(SimVehicle.State.WORKING)
	var u := fx.add(w, Fixture.carrier("m113a2", 1, team), Vector2(500, 600))
	u.vehicles[0].state = SimVehicle.State.IMMOBILISED
	assert_int(w.orders.move(u, Vector2(900, 600))).is_equal(SimOrders.Result.OK)
	assert_int(u.vehicles[0].crew).is_equal(0)
	assert_object(u.teams[0].vehicle).is_null()
	assert_str(u.teams[-1].title).is_equal("Crew of M113A2")
	assert_float(u.strength).is_equal(11.0)

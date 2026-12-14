extends GdUnitTestSuite
## Minefields: scenario fields, who knows of them, clearing, and enemy engineers mining.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()


func _field(w: SimWorld, at: Vector2, side := Stance.Side.ENEMY) -> SimZone:
	var z := SimZone.new(SimZone.Kind.MINEFIELD, at, EngineerSystem.MINEFIELD_RADIUS_M, side, INF)
	w.add_zone(z)
	return z


func test_scenario_minefields_are_laid_at_start() -> void:
	var s := ScenarioData.new()
	var m := ScenarioMinefield.new()
	m.position_m = Vector2(500, 1500)
	s.minefields.append(m)
	var back := ScenarioData.from_dict(DictReader.new(s.to_dict()))
	var w := fx.world()
	w.load_scenario(back, {})
	var fields := w.zones_of(SimZone.Kind.MINEFIELD)
	assert_int(fields.size()).is_equal(1)
	assert_vector(fields[0].centre_m).is_equal(Vector2(500, 1500))
	assert_int(fields[0].side).is_equal(Stance.Side.ENEMY)
	assert_bool(fields[0].known_to(Stance.Side.FRIEND)).is_false()


func test_engineers_spot_fields_in_sight_other_units_do_not() -> void:
	var w := fx.world()
	var z := _field(w, Vector2(500, 1500))
	var changed: Array[SimZone] = []
	w.events.minefield_changed.connect(func(f: SimZone) -> void: changed.append(f))
	fx.add(w, Fixture.infantry(), Vector2(500, 1700)).combat_mode = (
		Stance.CombatMode.FORCED_HOLD_FIRE
	)
	Fixture.run(w, 2.0)
	assert_bool(z.known_to(Stance.Side.FRIEND)).is_false()
	var far := fx.add(w, Fixture.engineers(), Vector2(500, 1900))
	Fixture.run(w, 2.0)
	assert_bool(z.known_to(Stance.Side.FRIEND)).is_false()
	far.position_m = Vector2(500, 1800)
	Fixture.run(w, 1.0)
	assert_bool(z.known_to(Stance.Side.FRIEND)).is_true()
	assert_array(changed).is_equal([z])


func test_a_mine_strike_shows_the_field_and_paths_avoid_it_after() -> void:
	var w := fx.world()
	var z := _field(w, Vector2(500, 1500))
	var inf := fx.add(w, Fixture.infantry(), Vector2(500, 1300))
	w.orders.move(inf, Vector2(500, 1700))
	var through := false
	for p in inf.mover.path:
		through = through or z.contains(p)
	assert_bool(through).is_true()
	for i in 4:
		var u := fx.add(w, Fixture.infantry(), Vector2(470 + i * 20, 1300))
		w.orders.move(u, Vector2(470 + i * 20, 1700))
	for u in w.units:
		u.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var hits: Array[SimEvents.Cause] = []
	w.events.unit_damaged.connect(
		func(_u: SimUnit, _n: int, c: SimEvents.Cause, _s: SimUnit) -> void: hits.append(c)
	)
	Fixture.run(w, 400.0)
	assert_array(hits).contains([SimEvents.Cause.MINE])
	assert_bool(z.known_to(Stance.Side.FRIEND)).is_true()
	var other := fx.add(w, Fixture.infantry(), Vector2(450, 1300))
	w.orders.move(other, Vector2(450, 1700))
	for p in other.mover.path:
		assert_bool(z.contains(p)).is_false()


func test_engineers_clear_a_known_field_from_its_edge() -> void:
	var w := fx.world()
	var z := _field(w, Vector2(500, 1500))
	var engr := fx.add(w, Fixture.engineers(), Vector2(500, 1800))
	engr.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var stores := engr.ammo.duplicate()
	var strength := engr.strength
	Fixture.run(w, 1.0)
	assert_int(w.orders.engineer(engr, EngineerTask.Kind.CLEAR, z.centre_m)).is_equal(
		SimOrders.Result.OK
	)
	assert_float(engr.mover.destination_m.distance_to(z.centre_m)).is_greater(z.radius_m)
	var done: Array[bool] = []
	w.events.engineer_task_completed.connect(
		func(t: EngineerTask) -> void: done.append(t.succeeded)
	)
	Fixture.run(w, 400.0 + EngineerSystem.CLEAR_S)
	assert_array(done).is_equal([true])
	assert_array(w.zones_of(SimZone.Kind.MINEFIELD)).is_empty()
	assert_dict(engr.ammo).is_equal(stores)
	assert_float(engr.strength).is_equal(strength)


func test_an_unknown_field_cannot_be_cleared() -> void:
	var w := fx.world()
	_field(w, Vector2(500, 1500))
	var engr := fx.add(w, Fixture.engineers(), Vector2(500, 1900))
	engr.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var done: Array[bool] = []
	w.events.engineer_task_completed.connect(
		func(t: EngineerTask) -> void: done.append(t.succeeded)
	)
	w.engineers.request(w, engr, EngineerTask.Kind.CLEAR, engr.position_m)
	Fixture.run(w, EngineerSystem.CLEAR_S + 1.0)
	assert_array(done).is_equal([false])
	assert_int(w.zones_of(SimZone.Kind.MINEFIELD).size()).is_equal(1)


func test_road_near_finds_the_closest_road_point() -> void:
	var w := fx.world()
	var road := TerrainLine.new()
	road.brush_id = "road"
	road.points = PackedVector2Array([Vector2(0, 1500), Vector2(800, 1500)])
	w.terrain_data.lines.append(road)
	var brush := TerrainBrush.new()
	brush.feature_type = TerrainBrush.FeatureType.LINEAR
	brush.road_bias = 0.5
	w.terrain = TerrainModel.new(w.terrain_data, {"road": brush})
	assert_vector(MinePlanner.road_near(w, Vector2(300, 1400), 300.0)).is_equal(Vector2(300, 1500))
	assert_bool(MinePlanner.road_near(w, Vector2(300, 1000), 300.0).is_finite()).is_false()

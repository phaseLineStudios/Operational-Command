extends GdUnitTestSuite
## Vehicle sights, size and engine noise: who sees and hears whom.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()


func test_vehicles_are_seen_further_than_soldiers() -> void:
	var w := fx.world()
	var eyes := fx.add(w, Fixture.infantry(), Vector2(100, 1900))  # sees 1500 m
	var tank := fx.add(w, Fixture.tanks(), Vector2(100, 250), Stance.Side.ENEMY)
	var men := fx.add(w, Fixture.infantry(), Vector2(200, 250), Stance.Side.ENEMY)
	assert_bool(w.los.can_see(eyes, tank)).is_true()  # 1650 m: a tall tank shows
	assert_bool(w.los.can_see(eyes, men)).is_false()


func test_night_sights_see_in_the_dark() -> void:
	var w := fx.world()
	w.start_time_of_day_s = 23.0 * 3600.0
	var target := fx.add(w, Fixture.infantry(), Vector2(100, 400), Stance.Side.ENEMY)
	var thermal := fx.add(w, Fixture.tanks(), Vector2(100, 1900))  # M60A3, 1500 m away
	var intensifier := fx.add(w, Fixture.carrier("leopard_1a1a1", 4), Vector2(150, 1900))
	var eyes := fx.add(w, Fixture.infantry(), Vector2(200, 1400))  # 1000 m away
	assert_bool(w.los.can_see(thermal, target)).is_true()
	assert_bool(w.los.can_see(intensifier, target)).is_false()  # about half its day range
	intensifier.position_m = Vector2(150, 1400)
	assert_bool(w.los.can_see(intensifier, target)).is_true()
	assert_bool(w.los.can_see(eyes, target)).is_false()


func test_thermal_spots_through_smoke_but_cannot_shoot_through_it() -> void:
	var w := fx.world()
	var tank := fx.add(w, Fixture.tanks(), Vector2(100, 1500))
	var eyes := fx.add(w, Fixture.infantry(), Vector2(130, 1500))
	var target := fx.add(w, Fixture.infantry(), Vector2(100, 1000), Stance.Side.ENEMY)
	w.add_zone(SimZone.new(SimZone.Kind.SMOKE, Vector2(110, 1250), 100.0, 0, INF))
	assert_bool(w.los.can_see(tank, target)).is_true()
	assert_bool(w.los.can_see(eyes, target)).is_false()
	assert_float(w.combat.factors(w, tank, target).x).is_equal(0.0)


func test_a_crewless_vehicle_sees_nothing() -> void:
	var w := fx.world()
	w.start_time_of_day_s = 23.0 * 3600.0
	var tank := fx.add(w, Fixture.tanks(), Vector2(100, 1900))
	var target := fx.add(w, Fixture.infantry(), Vector2(100, 1000), Stance.Side.ENEMY)
	for v: SimVehicle in tank.vehicles.slice(1):
		v.crew = 0
	assert_bool(w.los.can_see(tank, target)).is_true()  # one thermal sight left
	tank.vehicles[0].state = SimVehicle.State.DESTROYED
	assert_float(Sights.reach_m(tank, 1.0)).is_equal(0.0)


func test_moving_vehicles_are_heard_where_they_cannot_be_seen() -> void:
	var w := fx.world()
	var ears := fx.add(w, Fixture.infantry(), Vector2(500, 1900))
	var tanks := fx.add(w, Fixture.tanks(), Vector2(500, 700), Stance.Side.ENEMY)
	w.add_zone(SimZone.new(SimZone.Kind.SMOKE, Vector2(500, 1300), 300.0, 0, INF))
	var heard: Array[SimUnit] = []
	w.events.contact_heard.connect(func(_o: SimUnit, t: SimUnit) -> void: heard.append(t))
	Fixture.run(w, 1.0)
	assert_array(w.spotting.heard_by(ears)).is_empty()  # standing still: silent
	w.orders.move(tanks, Vector2(900, 700))
	Fixture.run(w, 1.0)
	assert_array(w.spotting.targets_of(ears)).is_empty()
	assert_array(w.spotting.heard_by(ears)).contains_exactly([tanks])
	assert_array(heard).contains_exactly([tanks])
	var knows := SideKnowledge.new(Stance.Side.FRIEND)
	knows.update(w)
	var at := knows.last_position(tanks)
	assert_vector(at).is_equal(SideKnowledge.rough(tanks.position_m))
	assert_float(at.distance_to(tanks.position_m)).is_less_equal(SideKnowledge.HEARD_GRID_M)
	tanks.position_m = Vector2(900, 100)  # 1900 m: out of earshot
	Fixture.run(w, SpottingSystem.FULL_CHECK_S + 0.2)
	assert_array(w.spotting.heard_by(ears)).is_empty()


func test_a_tank_looks_over_a_rise_that_hides_men() -> void:
	var w := fx.world()
	var ground := w.terrain.data.elevation
	var res := w.terrain.data.elevation_resolution_m
	for y in range(floori(980 / res), ceili(1020 / res) + 1):
		for x in ground.get_width():
			ground.set_pixel(x, y, Color(2.5, 0, 0))  # a rise 2.5 m high across the map at y 1000
	var tank := fx.add(w, Fixture.tanks(), Vector2(100, 1500))
	var eyes := fx.add(w, Fixture.infantry(), Vector2(150, 1500))
	var enemy_tank := fx.add(w, Fixture.tanks(), Vector2(100, 500), Stance.Side.ENEMY)
	var enemy_men := fx.add(w, Fixture.infantry(), Vector2(150, 500), Stance.Side.ENEMY)
	assert_bool(w.los.can_see(tank, enemy_tank)).is_true()  # 3.3 m sights over 3.3 m turret
	assert_bool(w.los.can_see(eyes, enemy_tank)).is_false()
	assert_bool(w.los.can_see(tank, enemy_men)).is_false()
	assert_float(w.combat.factors(w, tank, enemy_tank).x).is_greater(0.0)
	assert_float(w.combat.factors(w, tank, enemy_men).x).is_equal(0.0)


func test_mixed_units_are_heard_by_their_loudest_vehicle() -> void:
	var w := fx.world()
	var mixed := UnitData.new()
	mixed.vehicles.append(UnitVehicle.new("m548", 2))
	mixed.vehicles.append(UnitVehicle.new("m49a2c", 1))
	mixed.resolve(Content.library())
	var u := fx.add(w, mixed, Vector2(100, 100))
	assert_int(u.template.mobility).is_equal(Mobility.Profile.WHEELED)
	assert_int(Sights.loudest(u).data.mobility).is_equal(Mobility.Profile.TRACKED)

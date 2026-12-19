extends GdUnitTestSuite
## Mission lifecycle, clock, light, determinism and campaign carry-over.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()


func test_lifecycle_and_time_scale() -> void:
	var w := fx.world()
	assert_int(w.state).is_equal(SimWorld.State.RUNNING)
	w.time_scale = 2.0
	w.advance(1.0)
	assert_float(w.time_s).is_equal_approx(2.0, 0.001)
	w.pause()
	w.advance(5.0)
	assert_float(w.time_s).is_equal_approx(2.0, 0.001)
	w.step()
	assert_float(w.time_s).is_equal_approx(2.2, 0.001)
	w.complete()
	w.step()
	assert_float(w.time_s).is_equal_approx(2.2, 0.001)


func test_time_of_day_and_light() -> void:
	assert_float(SimWorld.parse_time_of_day("1983-01-01T05:30:00")).is_equal(5.5 * 3600.0)
	assert_float(SimWorld.parse_time_of_day("junk")).is_equal(12.0 * 3600.0)
	var w := fx.world()
	assert_float(w.light_at(Vector2(100, 100))).is_equal(1.0)
	w.start_time_of_day_s = 23.0 * 3600.0
	assert_float(w.light_at(Vector2(100, 100))).is_equal(SimWorld.NIGHT_LIGHT)
	w.start_time_of_day_s = 6.0 * 3600.0
	assert_float(w.light_at(Vector2(100, 100))).is_between(SimWorld.NIGHT_LIGHT, 1.0)
	w.start_time_of_day_s = 23.0 * 3600.0
	w.add_zone(SimZone.new(SimZone.Kind.ILLUMINATION, Vector2(100, 100), 500.0, 0, INF))
	assert_float(w.light_at(Vector2(100, 100))).is_equal(1.0)


func test_same_seed_same_battle() -> void:
	var outcome := func(seed: int) -> Array[float]:
		var w := fx.world(seed)
		var a := fx.add(w, Fixture.infantry(), Vector2(500, 1500))
		var b := fx.add(w, Fixture.infantry(), Vector2(500, 1900), Stance.Side.ENEMY)
		w.orders.move(a, Vector2(500, 1700))
		Fixture.run(w, 120.0)
		return [a.strength, b.strength, a.position_m.x, a.position_m.y, a.morale]
	assert_array(outcome.call(7)).is_equal(outcome.call(7))


func test_template_never_changes_and_state_carries_over() -> void:
	var w := fx.world()
	var t := Fixture.infantry()
	var a := fx.add(w, t, Vector2(500, 1500))
	fx.add(w, Fixture.infantry(), Vector2(500, 1800), Stance.Side.ENEMY)
	Fixture.run(w, 120.0)
	assert_float(a.strength).is_less(36.0)
	assert_int(t.strength).is_equal(36)
	assert_float(t.morale).is_equal(0.9)
	assert_int(t.ammo_caps[Ammo.Type.SMALL_ARMS]).is_equal(5200)
	var s := a.to_state()
	var p := PlacedUnit.new()
	var again := SimUnit.create(p, t, s)
	assert_float(again.strength).is_equal(a.strength)
	assert_int(again.ammo[Ammo.Type.SMALL_ARMS]).is_equal(a.ammo[Ammo.Type.SMALL_ARMS])


func test_one_long_frame_runs_a_bounded_number_of_ticks() -> void:
	var w := fx.world()
	w.time_scale = 4.0
	w.advance(30.0)
	assert_int(w.ticks).is_equal(SimWorld.MAX_CATCH_UP_TICKS)

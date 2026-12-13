extends GdUnitTestSuite
## Every real scenario with a map runs headless for ten minutes, deterministically, with its
## friendly units sent across the map.


func test_every_scenario_runs_and_repeats() -> void:
	var ran := 0
	for s in Content.all_scenarios():
		if s.terrain_id.is_empty() or Content.terrain(s.terrain_id) == null:
			continue
		var first := _run(s, 11)
		assert_array(first).override_failure_message("%s differs on rerun" % s.id).is_equal(
			_run(s, 11)
		)
		ran += 1
	assert_int(ran).is_greater(0)


func _run(s: ScenarioData, seed: int) -> Array:
	var map := Content.terrain(s.terrain_id)
	var w := SimWorld.new(
		map, Content.all_brushes(), Content.terrain_effects(), Content.ammo_damage(), seed
	)
	var templates: Dictionary[String, UnitData] = {}
	for p in s.units:
		var t := Content.unit(p.unit_id)
		if t:
			templates[p.unit_id] = t
	w.load_scenario(s, templates)
	w.start()
	var centre := w.terrain.size_m() * 0.5
	for u in w.units:
		if u.side == Stance.Side.FRIEND:
			w.orders.move(u, centre)
	var started := Time.get_ticks_msec()
	for i in roundi(600.0 / SimWorld.TICK_S):
		w.step()
	prints(
		"%s: %d units, 10 min in %d ms" % [s.id, w.units.size(), Time.get_ticks_msec() - started]
	)
	var out: Array = []
	for u in w.units:
		(
			assert_bool(Rect2(Vector2.ZERO, w.terrain.size_m()).grow(0.01).has_point(u.position_m))
			. is_true()
		)
		out.append_array([u.id, u.position_m, u.strength, u.morale, u.fuel])
	return out

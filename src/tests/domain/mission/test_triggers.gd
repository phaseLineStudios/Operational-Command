extends GdUnitTestSuite
## Triggers, their scripts, objectives and the end of a mission, on the shared test map.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()
var w: SimWorld
var scenario: ScenarioData
var sent: Array[String] = []


func before_test() -> void:
	w = fx.world()
	scenario = ScenarioData.new()
	scenario.briefing = Briefing.new()
	for id: String in ["take", "hold"]:
		var o := Objective.new()
		o.id = id
		scenario.briefing.objectives.append(o)
	sent.clear()


func _player(pos: Vector2, callsign := "ALPHA") -> SimUnit:
	var u := fx.add(w, Fixture.infantry(), pos)
	u.callsign = callsign
	u.playable = true
	return u


func _trigger(
	id: String, condition := "true", on_activate := "", on_deactivate := ""
) -> ScenarioTrigger:
	var t := ScenarioTrigger.new()
	t.id = id
	t.condition_expr = condition
	t.on_activate_expr = on_activate
	t.on_deactivate_expr = on_deactivate
	scenario.triggers.append(t)
	return t


func _mission() -> Mission:
	for u in w.units:
		var p := PlacedUnit.new()
		p.id = u.id
		scenario.units.append(p)
	var m := Mission.new(w, scenario, Content.voice_lines(), 3)
	assert_array(Array(m.triggers.problems)).is_empty()
	m.radio.message_sent.connect(func(msg: RadioMessage) -> void: sent.append(msg.spoken()))
	return m


func _play(m: Mission, seconds: float, dt := 0.1) -> void:
	for i in roundi(seconds / dt):
		m.update(dt)


func test_area_presence_activates_and_deactivates() -> void:
	var alpha := _player(Vector2(100, 100))
	var t := _trigger(
		"zone", "true", 'set_global("hits", get_global("hits", 0) + 1)', 'set_global("left", true)'
	)
	t.presence = ScenarioTrigger.Presence.PLAYER_INSIDE
	t.center_m = Vector2(500, 100)
	t.size_m = Vector2(100, 100)
	var m := _mission()
	_play(m, 1.0)
	assert_bool(m.triggers.is_active("zone")).is_false()
	alpha.position_m = Vector2(510, 90)
	_play(m, 0.5)
	assert_bool(m.triggers.is_active("zone")).is_true()
	alpha.position_m = Vector2(700, 100)
	_play(m, 0.5)
	alpha.position_m = Vector2(500, 100)
	_play(m, 0.5)
	assert_int(m.triggers.globals["hits"]).is_equal(2)
	assert_bool(m.triggers.globals["left"]).is_true()


func test_run_once_and_required_duration() -> void:
	var t := _trigger("late", "time_s() > 1", 'set_global("n", get_global("n", 0) + 1)')
	t.require_duration_s = 3.0
	t.run_once = true
	var m := _mission()
	_play(m, 3.5)
	assert_bool(m.triggers.globals.has("n")).is_false()
	_play(m, 2.0)
	assert_int(m.triggers.globals["n"]).is_equal(1)
	_play(m, 5.0)
	assert_int(m.triggers.globals["n"]).is_equal(1)


func test_objectives_fail_and_complete_and_the_mission_ends() -> void:
	_trigger("a", "time_s() > 1", 'complete_objective("take")')
	_trigger("b", "time_s() > 2", 'fail_objective("hold")\nsleep(5)\nset_global("done", true)')
	var m := _mission()
	var outcome: Array = []
	m.ended.connect(func(o: MissionObjectives.Outcome) -> void: outcome.append(o))
	_play(m, 4.0)
	assert_int(m.objectives.state("hold")).is_equal(MissionObjectives.State.FAILED)
	assert_array(outcome).is_empty()  # a script is still sleeping
	_play(m, 6.0)
	assert_bool(m.triggers.globals["done"]).is_true()
	assert_array(outcome).is_equal([MissionObjectives.Outcome.PARTIAL])
	assert_int(w.state).is_equal(SimWorld.State.COMPLETED)


func test_sleeps_wait_on_mission_or_real_time() -> void:
	_trigger("s", "true", 'sleep(2)\nset_global("game", true)')
	_trigger("u", "true", 'sleep_ui(2)\nset_global("ui", true)')
	w.pause()
	var m := _mission()
	_play(m, 3.0)
	assert_bool(m.triggers.globals.get("ui", false)).is_true()
	assert_bool(m.triggers.globals.get("game", false)).is_false()
	w.resume()
	_play(m, 3.0)
	assert_bool(m.triggers.globals.get("game", false)).is_true()


func test_blocking_dialogs_hold_the_script_and_pause_the_mission() -> void:
	var src := 'var who = "ALPHA"\nif true:\n\ttutorial_dialog("one " + who, "%Radio")\n'
	src += '\tshow_dialog("two", false, vec2(10, 20), true)\nset_global("after", true)'
	_trigger("d", "true", src)
	var m := _mission()
	var shown: Array[ScriptDialog] = []
	m.triggers.dialog_opened.connect(func(d: ScriptDialog) -> void: shown.append(d))
	_play(m, 0.5)
	assert_int(shown.size()).is_equal(1)
	assert_str(shown[0].text).is_equal("one ALPHA")
	assert_str(shown[0].target).is_equal("%Radio")
	assert_int(w.state).is_equal(SimWorld.State.PAUSED)
	m.triggers.close_dialog()
	assert_int(w.state).is_equal(SimWorld.State.RUNNING)
	assert_int(shown.size()).is_equal(2)
	assert_vector(shown[1].position_m).is_equal(Vector2(10, 20))
	assert_bool(m.triggers.globals.has("after")).is_false()
	m.triggers.close_dialog()
	assert_bool(m.triggers.globals["after"]).is_true()


func test_radio_commands_custom_commands_and_messages() -> void:
	_player(Vector2(100, 100))
	_trigger("heard", 'last_radio_command().contains("sitrep")', 'radio("HQ copies")')
	var check := _trigger("check", "false", 'radio("Read you five by five", "info", "ALPHA")')
	check.run_once = true
	var c := CustomCommand.new()
	c.keyword = "radio check"
	c.trigger_id = "check"
	scenario.custom_commands.append(c)
	var m := _mission()
	m.radio.transmit("alpha sitrep")
	m.radio.transmit("radio check")
	m.radio.transmit("radio check")
	_play(m, 20.0)
	assert_bool(sent.has("HQ copies")).is_true()
	assert_int(sent.count("Read you five by five")).is_equal(1)
	assert_str(m.triggers.last_radio_command).is_empty()


func test_triggering_units_and_unit_queries() -> void:
	var alpha := _player(Vector2(500, 100))
	var enemy := fx.add(w, Fixture.infantry(), Vector2(520, 100), Stance.Side.ENEMY)
	var t := _trigger(
		"q",
		"count_enemy > 0",
		(
			'set_global("in", is_unit_in_trigger_area("ALPHA"))\n'
			+ 'set_global("first", triggering_unit_enemy())\n'
			+ 'set_global("grid", get_unit_grid("ALPHA"))\n'
			+ 'set_unit_fuel("ALPHA", 18)\n'
			+ 'set_global("near", count_in_area("enemy", vec2(500, 100), vec2(200, 200)))'
		)
	)
	t.center_m = Vector2(500, 100)
	t.size_m = Vector2(200, 200)
	var m := _mission()
	_play(m, 0.5)
	assert_bool(m.triggers.globals["in"]).is_true()
	assert_str(m.triggers.globals["first"]).is_equal(enemy.id)
	assert_str(m.triggers.globals["grid"]).is_equal(
		MapGrid.to_reference(alpha.position_m, w.terrain_data)
	)
	assert_float(alpha.fuel).is_equal_approx(18.0, 0.01)
	assert_int(m.triggers.globals["near"]).is_equal(1)


func test_script_problems_are_listed() -> void:
	_trigger("bad", "true", 'complete_objective("nope")\nradio(unknown_thing)')
	var m := Mission.new(w, scenario, Content.voice_lines(), 3)
	assert_array(Array(m.triggers.problems)).has_size(2)


func test_mission_is_freed_when_dropped() -> void:
	_player(Vector2(100, 100))
	_trigger("s", "true", "sleep(100)")
	var m := _mission()
	_play(m, 1.0)
	var world_ref: WeakRef = weakref(w)
	var mission_ref: WeakRef = weakref(m)
	m = null
	w = null
	assert_object(mission_ref.get_ref()).is_null()
	assert_object(world_ref.get_ref()).is_null()

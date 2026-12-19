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
	id: String, condition := "return true", on_activate := "", on_deactivate := ""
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
	scenario.mission_script = "let hits = 0\nlet left = false"
	var t := _trigger("zone", "return true", "hits++", "left = true")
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
	scenario.mission_script = "let n = 0"
	var t := _trigger("late", "return time() > 1", "n++")
	t.require_duration_s = 3.0
	t.run_once = true
	var m := _mission()
	_play(m, 3.5)
	assert_int(m.triggers.globals["n"]).is_equal(0)
	_play(m, 2.0)
	assert_int(m.triggers.globals["n"]).is_equal(1)
	_play(m, 5.0)
	assert_int(m.triggers.globals["n"]).is_equal(1)


func test_a_condition_is_a_block_that_returns() -> void:
	scenario.mission_script = "let checks = 0"
	var condition := """
	checks++
	if (time() < 1) {
		return false
	}
	let late = time() > 2
	return late
	"""
	_trigger("c", condition, "")
	var m := _mission()
	_play(m, 1.5)
	assert_bool(m.triggers.is_active("c")).is_false()
	_play(m, 1.0)
	assert_bool(m.triggers.is_active("c")).is_true()
	assert_int(m.triggers.globals["checks"]).is_greater(10)


func test_objectives_fail_and_complete_and_the_mission_ends() -> void:
	scenario.mission_script = "let done = false"
	_trigger("a", "return time() > 1", 'objective("take").complete()')
	_trigger("b", "return time() > 2", 'objective("hold").fail()\nsleep(5)\ndone = true')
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
	scenario.mission_script = "let game = false\nlet ui = false"
	_trigger("s", "", "sleep(2)\ngame = true")
	_trigger("u", "", "sleepReal(2)\nui = true")
	w.pause()
	var m := _mission()
	_play(m, 3.0)
	assert_bool(m.triggers.globals["ui"]).is_true()
	assert_bool(m.triggers.globals["game"]).is_false()
	w.resume()
	_play(m, 3.0)
	assert_bool(m.triggers.globals["game"]).is_true()


func test_blocking_dialogs_hold_the_script_and_pause_the_mission() -> void:
	scenario.mission_script = "let after = false"
	var src := """
	let who = "ALPHA"
	if (true) {
		showDialog("one " + who, {pause: true, wait: true, pointAt: "%Radio"})
		showDialog("two", {at: pos(10, 20), wait: true})
	}
	after = true
	"""
	_trigger("d", "", src)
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
	assert_bool(m.triggers.globals["after"]).is_false()
	m.triggers.close_dialog()
	assert_bool(m.triggers.globals["after"]).is_true()


func test_radio_commands_custom_commands_and_messages() -> void:
	_player(Vector2(100, 100))
	_trigger("heard", 'return lastRadio().includes("sitrep")', 'radio("HQ copies")')
	var check := _trigger("check", "return false", 'unit("ALPHA").say("Read you five by five")')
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


func test_this_trigger_and_unit_objects() -> void:
	var alpha := _player(Vector2(500, 100))
	var enemy := fx.add(w, Fixture.infantry(), Vector2(520, 100), Stance.Side.ENEMY)
	scenario.mission_script = "let seen = {}"
	var t := _trigger(
		"q",
		'return thisTrigger.countInside("enemy") > 0',
		"""
		let a = unit("ALPHA")
		seen.inside = thisTrigger.contains(a)
		seen.first = thisTrigger.unitsInside("enemy")[0].id
		seen.grid = a.grid
		a.setFuel(18)
		seen.near = unitsInArea("enemy", pos(500, 100), pos(200, 200)).length
		seen.all = units("any").length
		seen.same = unit("ALPHA") == a
		"""
	)
	t.center_m = Vector2(500, 100)
	t.size_m = Vector2(200, 200)
	var m := _mission()
	_play(m, 0.5)
	var seen: Dictionary = m.triggers.globals["seen"]
	assert_bool(seen["inside"]).is_true()
	assert_str(seen["first"]).is_equal(enemy.id)
	assert_str(seen["grid"]).is_equal(MapGrid.to_reference(alpha.position_m, w.terrain_data))
	assert_float(alpha.fuel).is_equal_approx(18.0, 0.01)
	assert_int(seen["near"]).is_equal(1)
	assert_int(seen["all"]).is_equal(2)
	assert_bool(seen["same"]).is_true()


func test_mission_script_events_and_timers() -> void:
	var alpha := _player(Vector2(100, 100))
	scenario.mission_script = """
	let log = []
	setTimer("tick", 2, true)
	function onMissionStart() { log.push("start") }
	function onTimer(name) { log.push(name) }
	function onUnitDestroyed(unit) { log.push("lost " + unit.callsign) }
	function onObjectiveCompleted(o) { log.push("done " + o.id) }
	function onTriggerActivated(t) { log.push("trigger " + t.id) }
	"""
	_trigger("t", "return time() > 1", 'objective("take").complete()')
	var m := _mission()
	w.start()
	_play(m, 2.5)
	Casualties.apply(w, alpha, 999, SimEvents.Cause.DIRECT_FIRE, null)
	_play(m, 2.0)
	var got: Array = m.triggers.globals["log"]
	assert_array(got).contains_exactly(
		["start", "done take", "trigger t", "tick", "lost ALPHA", "tick"]
	)


func test_drawing_events_fire_only_when_the_player_adds() -> void:
	scenario.mission_script = "let seen = []\nfunction onDrawing(n) { seen.push(n) }"
	var m := _mission()
	m.triggers.drawings = 2
	m.triggers.drawings = 1  # erased one
	m.triggers.drawings = 2
	assert_array(m.triggers.globals["seen"] as Array).contains_exactly([2, 2])


func test_script_problems_are_listed() -> void:
	scenario.mission_script = "function onNothing() {}"
	_trigger("bad", "return true", 'objective("nope").complete()\nradio(unknownThing)')
	var m := Mission.new(w, scenario, Content.voice_lines(), 3)
	assert_array(Array(m.triggers.problems)).has_size(3)


func test_a_mistake_while_running_is_reported() -> void:
	var failed: Array[String] = []
	_trigger("oops", "", 'let u = unit("NOBODY")\nu.say("hi")')
	scenario.units.clear()
	var m := Mission.new(w, scenario, Content.voice_lines(), 3)
	m.triggers.script_failed.connect(func(_l: String, msg: String) -> void: failed.append(msg))
	_play(m, 0.5)
	assert_str(failed[0]).contains("line 2: cannot call .say() on null")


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


func test_linked_units_and_slots_join_when_their_trigger_activates() -> void:
	var s := ScenarioData.new()
	for id: String in ["first", "later"]:
		var p := PlacedUnit.new()
		p.id = id
		p.unit_id = "tank"
		s.units.append(p)
	var linked := ScenarioTrigger.new()
	linked.synced_units = [1]
	s.triggers.append(linked)
	var loaded := fx.world()
	loaded.load_scenario(s, {"tank": Fixture.tanks()})
	assert_array(loaded.units.map(func(u: SimUnit) -> String: return u.id)).is_equal(["first"])
	assert_object(loaded.unit("later")).is_same(loaded.waiting[0])

	_player(Vector2(100, 100))
	for key: String in ["CHARLIE", "DELTA"]:
		var p := PlacedUnit.new()
		p.id = key
		p.callsign = key
		p.playable = true
		w.hold_unit(SimUnit.create(p, Fixture.tanks()))
	scenario.mission_script = """
	let log = []
	function onUnitJoined(unit) { log.push(unit.callsign) }
	"""
	var t := _trigger("reinforce", "return time() > 1")
	var slot := UnitSlot.new()
	slot.key = "DELTA"
	scenario.deployment.slots.append(slot)
	var m := _mission()
	var charlie := PlacedUnit.new()
	charlie.id = "CHARLIE"
	scenario.units.append(charlie)
	t.synced_units = [1]
	t.synced_slots = [0]
	w.start()
	_play(m, 0.5)
	assert_int(w.units.size()).is_equal(1)
	_play(m, 1.0)
	assert_int(w.units.size()).is_equal(3)
	assert_array(w.waiting).is_empty()
	assert_array(m.triggers.globals["log"] as Array).contains_exactly(["CHARLIE", "DELTA"])
	assert_bool(m.record.start.has("DELTA")).is_true()


func test_scripts_reset_and_remove_miles_and_set_ammo() -> void:
	var alpha := _player(Vector2(100, 100))
	alpha.miles = true
	var rot := fx.add(w, Fixture.tanks(), Vector2(100, 300), Stance.Side.ENEMY)
	rot.callsign = "ROT"
	rot.miles = true
	rot.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	scenario.mission_script = """
	let log = []
	function onMilesKill(unit, shooter) {
		log.push(unit.callsign + " by " + shooter.callsign + " " + unit.milesOut)
		unit.resetMiles()
		log.push(unit.milesOut)
		shooter.removeMiles()
		shooter.setAmmo(50)
		log.push(shooter.miles)
	}
	"""
	var m := _mission()
	Casualties.apply(w, alpha, 99, SimEvents.Cause.DIRECT_FIRE, rot)
	_play(m, 0.5)
	assert_array(m.triggers.globals["log"] as Array).contains_exactly(
		["ALPHA by ROT true", false, false]
	)
	assert_bool(alpha.is_active()).is_true()
	assert_int(rot.ammo[Ammo.Type.TANK_GUN]).is_equal(
		rot.template.ammo_caps[Ammo.Type.TANK_GUN] / 2
	)


func test_scripts_dismount_and_mount_up() -> void:
	var team := UnitTeam.new()
	team.men = 9
	team.rides = "m113a2"
	team.weapons.append(WeaponMount.new("m16a1", 9, 900))
	var alpha := fx.add(w, Fixture.carrier("m113a2", 1, team), Vector2(100, 100))
	alpha.callsign = "ALPHA"
	scenario.mission_script = """
	let out = unit("ALPHA").dismount()
	sleep(10)
	unit("ALPHA").mountUp()
	"""
	var m := _mission()
	_play(m, 0.5)
	assert_bool(m.triggers.globals["out"] as bool).is_true()
	assert_object(alpha.teams[0].vehicle).is_null()
	_play(m, 11.0)
	assert_object(alpha.teams[0].vehicle).is_same(alpha.vehicles[0])


func test_scripts_count_vehicles_left() -> void:
	var tanks := fx.add(w, Fixture.tanks(), Vector2(100, 100))
	tanks.callsign = "ALPHA"
	VehicleDamage.destroy(w, tanks, tanks.vehicles[0], SimEvents.Cause.DIRECT_FIRE, null)
	scenario.mission_script = """
	let a = unit("ALPHA")
	let counts = [a.vehicles, a.vehiclesLeft, a.onFoot]
	"""
	var m := _mission()
	_play(m, 0.5)
	assert_array(m.triggers.globals["counts"] as Array).contains_exactly([4, 3, true])

extends GdUnitTestSuite
## Scripts and the radio net: other stations, jamming; sounds scripts play.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()
var w: SimWorld
var scenario: ScenarioData


func before_test() -> void:
	w = fx.world()
	scenario = ScenarioData.new()


func _player(pos: Vector2) -> SimUnit:
	var u := fx.add(w, Fixture.infantry(), pos)
	u.callsign = "ALPHA"
	u.playable = true
	return u


func _trigger(id: String, condition: String, on_activate: String) -> void:
	var t := ScenarioTrigger.new()
	t.id = id
	t.condition_expr = condition
	t.on_activate_expr = on_activate
	scenario.triggers.append(t)


func _mission() -> Mission:
	for u in w.units:
		var p := PlacedUnit.new()
		p.id = u.id
		scenario.units.append(p)
	var m := Mission.new(w, scenario, Content.voice_lines(), 3)
	assert_array(Array(m.triggers.problems)).is_empty()
	return m


func _play(m: Mission, seconds: float, dt := 0.1) -> void:
	for i in roundi(seconds / dt):
		m.update(dt)


func test_other_stations_jamming_and_sounds() -> void:
	var alpha := _player(Vector2(100, 100))
	var played: Array[String] = []
	scenario.mission_script = "let jammed = false"
	_trigger(
		"go",
		"",
		(
			'radio("Radio check, over.", {from: "RANGE CONTROL", voice: "norman"})\n'
			+ 'playSound("sfx_distant_artillery_impact", {loop: true, volume: -6})\n'
			+ "jamRadio(10)\njammed = isJammed()"
		)
	)
	var m := _mission()
	var messages: Array[RadioMessage] = []
	m.radio.message_sent.connect(func(msg: RadioMessage) -> void: messages.append(msg))
	m.triggers.sounds.played.connect(
		func(n: String, _p: String, loop: bool, db: float) -> void:
			played.append("%s %s %d" % [n, loop, db])
	)
	m.triggers.sounds.stopped.connect(func(n: String) -> void: played.append("stop " + n))
	w.start()
	_play(m, 1.0)
	assert_bool(m.triggers.globals["jammed"] as bool).is_true()
	assert_array(played).contains_exactly(["sfx_distant_artillery_impact true -6"])
	assert_array(messages).is_empty()  # the call waits for the jamming to clear
	m.radio.transmit("ALPHA, move to grid 123456")
	assert_bool(alpha.mover.has_destination()).is_false()  # lost in the noise
	_play(m, 10.0)
	assert_bool(m.radio.is_jammed()).is_false()
	assert_int(messages.size()).is_equal(1)
	assert_str(messages[0].speaker()).is_equal("RANGE CONTROL")
	assert_str(messages[0].voice).is_equal("norman")
	assert_str(messages[0].spoken()).is_equal("Radio check, over.")


func test_a_missing_sound_is_a_mistake() -> void:
	_player(Vector2(100, 100))
	_trigger("go", "", 'playSound("no_such_sound")')
	var m := _mission()
	var failed: Array[String] = []
	m.triggers.script_failed.connect(func(_l: String, msg: String) -> void: failed.append(msg))
	w.start()
	_play(m, 0.5)
	assert_str(" ".join(failed)).contains("no sound named")


func test_an_unknown_voice_is_a_mistake() -> void:
	_trigger("go", "", 'radio("Hello", {voice: "nroman"})')
	var m := _mission()
	var failed: Array[String] = []
	m.triggers.script_failed.connect(func(_l: String, msg: String) -> void: failed.append(msg))
	w.start()
	_play(m, 0.5)
	assert_str(" ".join(failed)).contains('no voice named "nroman"')


func test_a_named_stamp_on_the_map_is_a_place_for_orders() -> void:
	_player(Vector2(500, 500))
	var stamp := DrawingStamp.new()
	stamp.label = "Checkpoint Kilo"
	stamp.position_m = Vector2(900, 600)
	scenario.drawings.append(stamp)
	var m := _mission()
	var orders := m.radio.transmit("Alpha, move to Checkpoint Kilo")
	assert_int(orders.size()).is_equal(1)
	assert_vector(orders[0].place_m).is_equal(Vector2(900, 600))


func test_a_sound_placed_by_direction_and_distance() -> void:
	_trigger("go", "", 'playSound3D("sfx_distant_siren_air_raid", 90, 10, 1500, {loop: true})')
	var m := _mission()
	var placed: Array[Vector3] = []
	m.triggers.sounds.played_at.connect(
		func(_n: String, _p: String, loop: bool, _db: float, place: Vector3) -> void:
			assert_bool(loop).is_true()
			placed.append(place)
	)
	w.start()
	_play(m, 0.5)
	assert_array(placed).contains_exactly([Vector3(90, 10, 1500)])
	var at := ScriptSoundPlayer.position_of(placed[0], Vector3.ZERO)
	assert_vector(at).is_equal_approx(Vector3(1477.2, 260.5, 0), Vector3.ONE)  # east, a bit up
	var north := ScriptSoundPlayer.position_of(Vector3(0, 0, 100), Vector3.ZERO)
	assert_vector(north).is_equal_approx(Vector3(0, 0, -100), Vector3.ONE * 0.01)

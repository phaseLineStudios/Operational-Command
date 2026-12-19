extends GdUnitTestSuite
## Crested Cap plays through from the first radio check to the troop moving out, with the
## orders a player gives by radio. Prints each lane's mission time.

const TROOP: Array[String] = ["ALPHA", "BRAVO", "CHARLIE", "DELTA"]

var m: Mission
var _errors: Array[String] = []
var _lane_start_s := 0.0


func before_test() -> void:
	m = MissionFixture.mission_for(Content.scenario("us_crested_cap"))
	m.triggers.script_failed.connect(
		func(label: String, message: String) -> void: _errors.append("%s: %s" % [label, message])
	)
	m.world.start()


# Run the mission until objective [param id] is decided or [param limit_s] mission seconds pass.
func _until(id: String, limit_s: float) -> MissionObjectives.State:
	var end_s := m.world.time_s + limit_s
	while m.objectives.state(id) == MissionObjectives.State.PENDING and m.world.time_s < end_s:
		_step()
	var took := m.world.time_s - _lane_start_s
	prints(
		(
			"LANE %s: %s after %.0f s"
			% [id, MissionObjectives.State.find_key(m.objectives.state(id)), took]
		)
	)
	_lane_start_s = m.world.time_s
	if m.objectives.state(id) != MissionObjectives.State.SUCCESS:
		_report()
	return m.objectives.state(id)


# Where everyone is and what the script holds, for a lane that went wrong.
func _report() -> void:
	var g := m.triggers.globals
	prints("  globals", g.keys().map(func(k: String) -> String: return "%s=%s" % [k, g[k]]))
	for u in m.world.units:
		prints(
			(
				"  %s (%.0f,%.0f) str %.0f miles %.0f fuel %.0f %s"
				% [
					u.callsign,
					u.position_m.x,
					u.position_m.y,
					u.strength,
					u.miles_loss,
					u.fuel,
					"active" if u.is_active() else "OUT"
				]
			)
		)


func _step() -> void:
	m.update(0.2)
	while m.triggers.current_dialog():
		m.triggers.close_dialog()


func _wait(seconds: float) -> void:
	var end_s := m.world.time_s + seconds
	while m.world.time_s < end_s:
		_step()


func _say(text: String) -> void:
	m.radio.transmit(text)
	_step()


func _all(order: String, callsigns: Array[String] = TROOP) -> void:
	for c in callsigns:
		_say("%s, %s" % [c, order])


func _ok(id: String, limit_s: float) -> void:
	var got := _until(id, limit_s)
	assert_int(got).override_failure_message("%s: %s" % [id, _errors]).is_equal(
		MissionObjectives.State.SUCCESS
	)


func test_a_player_gets_through_every_lane() -> void:
	_wait(5.0)
	m.triggers.camera_moved_m = 2.0  # the camera lesson waits for the player to look around
	_wait(2.0)
	m.triggers.camera_zooms = 2
	_wait(5.0)
	_say("All stations, this is Sabre 6, radio check, over")
	_ok("lane1_radio", 120.0)
	m.triggers.drawings = 3
	_ok("lane1_graphics", 60.0)
	_wait(20.0)  # the tanks drive in
	_all("move to Checkpoint Kilo")
	_ok("lane2_march", 1200.0)
	_wait(30.0)
	_all("recon grid 646 817", ["ALPHA", "BRAVO"])
	_all("move to grid 652 816", ["CHARLIE", "DELTA"])
	_ok("lane3_contact", 1200.0)
	_wait(20.0)
	_say("Echo, fire smoke grid 648 814")
	_all("fall back to Copper")
	var charlie := m.world.unit_by_callsign("CHARLIE")
	charlie.miles_loss = charlie.strength  # put out of the exercise late in lane 4
	_ok("lane4_break", 1200.0)
	_wait(20.0)
	assert_bool(charlie.is_active()).override_failure_message("reset for lane 5").is_true()
	_say("Foxtrot, build bridge at Crossing Site")
	_wait(400.0)
	_all("move to Assembly Area")
	charlie.miles_loss = charlie.strength  # and again during lane 5
	_ok("lane5_cross", 1500.0)
	_wait(20.0)
	assert_bool(charlie.is_active()).override_failure_message("reset for lane 6").is_true()
	_say("Golf, move to Charlie")
	_wait(240.0)
	_say("Golf, move to Delta")
	_ok("lane6_fuel", 1200.0)
	assert_float(charlie.fuel).is_greater(SimUnit.FUEL_CAPACITY * 0.9)  # filled, not skipped
	for c: String in TROOP:
		_say("Golf, move to %s" % c)
		_wait(200.0)
	_ok("live_ammo", 1200.0)
	_all("move to Release Point", ["ALPHA", "BRAVO", "CHARLIE", "DELTA", "ECHO", "FOXTROT", "GOLF"])
	_ok("move_out", 1500.0)
	assert_array(_errors).is_empty()
	prints("TOTAL %.0f s mission time" % m.world.time_s)

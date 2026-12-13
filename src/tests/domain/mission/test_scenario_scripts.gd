extends GdUnitTestSuite
## Every real scenario's trigger scripts load without problems, and play.


func test_every_scenario_script_loads() -> void:
	for s in Content.all_scenarios():
		var m := MissionFixture.mission_for(s)
		if m == null:
			continue
		assert_array(Array(m.triggers.problems)).override_failure_message(s.id).is_empty()


## The tutorial's first lanes, played through the radio and the table with every dialog
## closed as it opens.
func test_tutorial_lane_one() -> void:
	var m := MissionFixture.mission_for(Content.scenario("us_crested_cap"))
	var heard: Array[String] = []
	m.radio.message_sent.connect(func(msg: RadioMessage) -> void: heard.append(msg.spoken()))
	var dialogs: Array[String] = []
	var play := func(seconds: float) -> void:
		for i in roundi(seconds / 0.1):
			m.update(0.1)
			while m.triggers.current_dialog():
				dialogs.append(m.triggers.current_dialog().text)
				m.triggers.close_dialog()
	play.call(30.0)
	assert_str(dialogs[0]).starts_with("Welcome to Operational Command!")
	assert_str(m.triggers.globals["tutorial_unit"]).is_not_empty()
	m.radio.transmit("radio check")
	play.call(10.0)
	assert_int(m.objectives.state("lane_1_comms")).is_equal(MissionObjectives.State.SUCCESS)
	assert_bool(heard.has("Company this is Alpha. I Read you five by five.")).is_true()
	m.triggers.counters = 1
	play.call(10.0)
	assert_int(m.objectives.state("unit_markers")).is_equal(MissionObjectives.State.SUCCESS)
	m.triggers.drawings = 1
	play.call(10.0)
	assert_int(m.objectives.state("draw_plan")).is_equal(MissionObjectives.State.SUCCESS)
	m.world.start()
	play.call(10.0)
	assert_int(m.objectives.state("set_time")).is_equal(MissionObjectives.State.SUCCESS)


## Every scenario plays ten minutes with its triggers, tasks and commanders, dialogs closed as
## they open, without script errors.
func test_every_scenario_plays_ten_minutes() -> void:
	for s in Content.all_scenarios():
		var m := MissionFixture.mission_for(s)
		if m == null:
			continue
		m.world.start()
		var started := Time.get_ticks_msec()
		var worst := 0
		for i in 6000:
			var t := Time.get_ticks_msec()
			m.update(0.1)
			worst = maxi(worst, Time.get_ticks_msec() - t)
			while m.triggers.current_dialog():
				m.triggers.close_dialog()
		prints(
			(
				"PLAYED %s: %.0f s mission time in %d ms, worst frame %d ms, jobs %s"
				% [s.id, m.world.time_s, Time.get_ticks_msec() - started, worst, _jobs(m)]
			)
		)
		assert_int(worst).override_failure_message("%s: slow frame" % s.id).is_less(250)


func _jobs(m: Mission) -> String:
	var out := PackedStringArray()
	for u in m.world.units:
		for side: Stance.Side in m.commanders:
			var c: Commander = m.commanders[side]
			if c.runs(u):
				out.append("%s:%s" % [u.callsign, Commander.Job.find_key(c.job_of(u))])
	return ",".join(out)

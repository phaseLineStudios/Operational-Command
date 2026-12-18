extends GdUnitTestSuite
## Every real scenario's scripts load without problems, and play.

## Scenarios still scripted in the old language; they are being rewritten. Take a scenario
## off this list once its scripts are in the new language.
const AWAITING_REWRITE: Array[String] = ["Rhine_Bridge", "us_border_probe", "us_crested_cap"]


func test_every_scenario_script_loads() -> void:
	for s in Content.all_scenarios():
		if s.id in AWAITING_REWRITE:
			continue
		var m := MissionFixture.mission_for(s)
		if m == null:
			continue
		assert_array(Array(m.triggers.problems)).override_failure_message(s.id).is_empty()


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

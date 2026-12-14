extends GdUnitTestSuite

const EDITOR := preload("res://editors/campaign/campaign_editor.tscn")
const DIR := "user://test_campaign_editor"

var _editor: CampaignEditor


func before_test() -> void:
	Content.save_to = DIR
	Content.user_dir = DIR
	_editor = auto_free(EDITOR.instantiate())
	add_child(_editor)
	await get_tree().process_frame


func after_test() -> void:
	Content.save_to = ""
	Content.user_dir = "user://content"
	Content.reload()
	for kind: String in ["campaigns", "scenarios"]:
		var dir := ProjectSettings.globalize_path("%s/%s" % [DIR, kind])
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))


func test_missions_are_added_ordered_and_removed_with_undo() -> void:
	_editor.add_mission("us_crested_cap")
	_editor.add_mission("us_border_probe")
	_editor.add_mission("us_crested_cap")
	assert_array(_editor.campaign().scenario_ids).is_equal(["us_crested_cap", "us_border_probe"])
	_editor.move_mission(1, -1)
	assert_array(_editor.campaign().scenario_ids).is_equal(["us_border_probe", "us_crested_cap"])
	_editor.remove_mission(0)
	assert_array(_editor.campaign().scenario_ids).is_equal(["us_crested_cap"])
	_editor.doc.history.undo()
	_editor.doc.history.undo()
	assert_array(_editor.campaign().scenario_ids).is_equal(["us_crested_cap", "us_border_probe"])


func test_pins_and_subtitles_are_saved_into_the_missions() -> void:
	_editor.add_mission("us_crested_cap")
	_editor.pin("us_crested_cap", Vector2(0.25, 0.75))
	var cue := SubtitleCue.new()
	cue.text = "Hello"
	_editor.edit(
		"Edit subtitles", func() -> void: _editor.missions["us_crested_cap"].subtitles.append(cue)
	)
	_editor.campaign().id = "test_campaign"
	assert_int(Content.save("campaigns", _editor.campaign())).is_equal(OK)
	_editor.shell.saved.emit(_editor.doc)
	var back := Content.fresh("scenarios", "us_crested_cap") as ScenarioData
	assert_vector(back.map_position).is_equal(Vector2(0.25, 0.75))
	assert_str(back.subtitles[-1].text).is_equal("Hello")
	assert_array(Content.fresh("campaigns", "test_campaign").get("scenario_ids")).is_equal(
		["us_crested_cap"]
	)


func test_undo_puts_a_pin_back() -> void:
	_editor.add_mission("us_crested_cap")
	var was := _editor.missions["us_crested_cap"].map_position
	_editor.pin("us_crested_cap", Vector2(0.9, 0.1))
	_editor.doc.history.undo()
	assert_vector(_editor.missions["us_crested_cap"].map_position).is_equal(was)


func test_subtitle_timer_adds_updates_and_deletes_cues_in_order() -> void:
	var timer: SubtitleTimer = auto_free(SubtitleTimer.new())
	var first := SubtitleCue.new()
	first.start_time = 10.0
	first.end_time = 12.0
	first.text = "Second"
	var from: Array[SubtitleCue] = [first]
	timer.setup("", from)
	timer._start.value = 1.0
	timer._end.value = 3.0
	timer._text.text = "First"
	timer.add_cue()
	assert_str(timer.cues[0].text).is_equal("First")
	assert_str(timer.caption_at(11.0)).is_equal("Second")
	assert_str(timer.caption_at(5.0)).is_equal("")
	timer.pick(1)
	timer._end.value = 20.0
	timer.update_cue()
	assert_float(timer.cues[1].end_time).is_equal(20.0)
	assert_float(first.end_time).is_equal(12.0)  # the mission's own cue is untouched
	timer.pick(0)
	timer.delete_cue()
	assert_int(timer.cues.size()).is_equal(1)

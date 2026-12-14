extends GdUnitTestSuite
## Before the mission: the intro video's subtitles, the briefing board and unit selection.

const BRIEFING := preload("res://ui/menus/briefing.tscn")
const UNIT_SELECT := preload("res://ui/menus/unit_select.tscn")
const MissionVideo := preload("res://ui/menus/mission_video.gd")


func before_test() -> void:
	Session.mode = Session.Mode.QUICK_PLAY
	Session.save = null
	Session.scenario = Content.scenario("us_crested_cap")


func after_test() -> void:
	Session.scenario = null


func test_subtitles_follow_the_video() -> void:
	var cue := SubtitleCue.new()
	cue.start_time = 1.0
	cue.end_time = 2.0
	cue.text = "Hello"
	var cues: Array[SubtitleCue] = [cue]
	assert_str(MissionVideo.cue_at(cues, 0.5)).is_empty()
	assert_str(MissionVideo.cue_at(cues, 1.5)).is_equal("Hello")
	assert_str(MissionVideo.cue_at(cues, 2.0)).is_empty()


func test_the_board_pins_intel_items_where_the_briefing_puts_them() -> void:
	var s: ScenarioData = Session.scenario.duplicate()
	s.briefing = Briefing.new()
	var item := IntelItem.new()
	item.title = "Photo"
	item.kind = IntelItem.Kind.IMAGE
	item.content_path = "res://icon.png"
	item.board_position = Vector2(0.5, 0.5)
	s.briefing.intel_items = [item]
	Session.scenario = s
	var board: Control = auto_free(BRIEFING.instantiate())
	add_child(board)
	await get_tree().process_frame
	var layer: Control = board.get_node(
		"OCMenuContainer/Column/MarginContainer2/BoxContainer/ItemsLayer"
	)
	var pin: Button = layer.get_child(0)
	assert_vector(pin.position + pin.size / 2.0).is_equal_approx(layer.size / 2.0, Vector2.ONE)
	pin.pressed.emit()
	var viewer := board.get_child(board.get_child_count() - 1) as ZoomViewer
	assert_object(viewer).is_not_null()
	viewer.zoom_at(Vector2.ZERO, 2.0)
	assert_vector(viewer.page.scale).is_equal(Vector2(2, 2))


func test_unit_select_fills_the_slots_then_deploys() -> void:
	var screen: Control = auto_free(UNIT_SELECT.instantiate())
	add_child(screen)
	var plan: DeploymentPlan = screen.get("plan")
	var deploy: Button = screen.get_node("%Deploy")
	assert_bool(deploy.disabled).is_true()
	var picks := MissionSetup.default_assignments(Session.scenario)
	for key in picks:
		screen.call("_on_dropped", key, picks[key], "")
	assert_bool(plan.complete()).is_true()
	assert_bool(deploy.disabled).is_false()
	var shown: Array[String] = screen.call("visible_cards")
	for id: String in picks.values():
		assert_array(shown).not_contains([id])
	screen.call("_reset")
	assert_bool(deploy.disabled).is_true()

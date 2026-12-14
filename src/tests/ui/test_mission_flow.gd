extends GdUnitTestSuite
## Before the mission: the intro video's subtitles, the briefing board and unit selection.

const BRIEFING := preload("res://ui/menus/briefing.tscn")
const UNIT_SELECT := preload("res://ui/menus/unit_select.tscn")
const DEBRIEF := preload("res://ui/menus/debrief.tscn")
const MissionVideo := preload("res://ui/menus/mission_video.gd")


func before_test() -> void:
	Session.mode = Session.Mode.QUICK_PLAY
	Session.save = null
	Session.scenario = Content.scenario("us_crested_cap")


func after_test() -> void:
	Session.forget_plan()
	Session.scenario = null
	Session.result = null
	Session.states = {}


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


func _result() -> MissionResult:
	var r := MissionResult.new()
	r.scenario_id = Session.scenario.id
	r.outcome = MissionResult.Outcome.PARTIAL
	r.objective_points = 40
	r.max_points = 60
	r.score = 33
	var o := MissionResult.ObjectiveResult.new()
	o.title = "Take the bridge"
	o.score = 40
	o.state = MissionObjectives.State.SUCCESS
	r.objectives.append(o)
	var u := MissionResult.UnitResult.new()
	u.template_id = "scout_plt_1a111_acr"
	u.title = "Scouts"
	u.kills = 3
	u.experience_gained = 25.0
	r.units.append(u)
	return r


func test_the_debrief_shows_the_result_and_awards_one_commendation() -> void:
	var save := CampaignSave.new()
	var state := UnitState.new()
	state.experience = 5.0
	save.unit_states["scout_plt_1a111_acr"] = state
	Session.save = save
	Session.saves = SaveStore.new("user://test_debrief_saves")
	Session.result = _result()
	Session.states = {"scout_plt_1a111_acr": state}
	var screen: Control = auto_free(DEBRIEF.instantiate())
	add_child(screen)
	var title: Label = screen.get_node("Root/BottomBar/Title")
	assert_str(title.text).contains("PARTIAL")
	var row := screen.get_node("Root/Content/RightCol/UnitsPanel/VBoxContainer/Units") as Tree
	var first := row.get_root().get_first_child()
	assert_str(first.get_text(2)).is_equal("3")
	assert_str(first.get_text(5)).is_equal("30")
	var assign: Button = screen.get_node(
		"Root/Content/RightCol/CommendationPanel/VBoxContainer/Assign"
	)
	assign.pressed.emit()
	assert_float(state.experience).is_equal(5.0 + CampaignProgress.COMMENDATION_XP)
	assert_bool(assign.disabled).is_true()
	var dir := ProjectSettings.globalize_path("user://test_debrief_saves")
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	Session.save = null
	Session.saves = SaveStore.new()


func test_the_unit_selection_is_kept_until_a_mission_ends() -> void:
	var plan := Session.plan()
	plan.replacement_pool = 0
	assert_object(Session.plan()).is_same(plan)
	Session.scenario = Content.scenario("Rhine_Bridge")
	assert_object(Session.plan()).is_not_same(plan)

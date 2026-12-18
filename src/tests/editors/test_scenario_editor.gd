extends GdUnitTestSuite

const EDITOR := preload("res://editors/scenario/scenario_editor.tscn")

var _editor: ScenarioEditor
var _data: ScenarioData


func before_test() -> void:
	_editor = auto_free(EDITOR.instantiate())
	add_child(_editor)
	await get_tree().process_frame
	_data = ScenarioData.new()
	_data.title = "Test"
	_data.terrain_id = "fulda_gap"
	_editor.shell.open_document(EditorDocument.new("scenarios", _data))


func _mouse(pos: Vector2, pressed: bool, ctrl := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.ctrl_pressed = ctrl
	_editor.view.map_input.emit(e, pos)


func _move(pos: Vector2) -> void:
	_editor.view.map_input.emit(InputEventMouseMotion.new(), pos)


func test_places_a_unit_with_tasks_and_undoes() -> void:
	_editor.place_unit(Content.unit("us_acr_scout_plt_1983"), Stance.Side.FRIEND, Vector2(500, 500))
	_editor.place_task(func() -> ScenarioTask: return MoveTask.new(), Vector2(800, 500))
	_editor.place_task(func() -> ScenarioTask: return WaitTask.new(), Vector2(900, 500))
	assert_array(ScenarioEdits.unit_chain(_data, 0)).is_equal([0, 1])
	assert_array(_editor.doc.past()).is_equal(["Place unit", "Place task", "Place task"])
	_editor.doc.history.undo()
	assert_int(_data.tasks.size()).is_equal(1)
	_editor.place_unit(Content.unit("us_acr_scout_plt_1983"), Stance.Side.FRIEND, Vector2(10, 10))
	assert_int(_data.units.size()).is_equal(1)


func test_a_task_needs_a_selected_unit() -> void:
	_editor.place_task(func() -> ScenarioTask: return MoveTask.new(), Vector2(800, 500))
	assert_array(_data.tasks).is_empty()


func test_drag_moves_as_one_undo_step() -> void:
	_editor.place_trigger(Vector2(500, 500))
	_editor.set_tool(null)
	_mouse(Vector2(500, 500), true)
	_move(Vector2(600, 550))
	_move(Vector2(700, 600))
	_mouse(Vector2(700, 600), false)
	assert_vector(_data.triggers[0].center_m).is_equal(Vector2(700, 600))
	assert_str(_editor.doc.past()[-1]).is_equal("Move")
	_editor.doc.history.undo()
	assert_vector(_data.triggers[0].center_m).is_equal(Vector2(500, 500))


func test_ctrl_drag_links_a_trigger_to_a_unit() -> void:
	_editor.place_unit(Content.unit("us_acr_scout_plt_1983"), Stance.Side.FRIEND, Vector2(500, 500))
	_editor.place_trigger(Vector2(1500, 1500))
	_mouse(Vector2(1500, 1500), true, true)
	_move(Vector2(500, 500))
	_mouse(Vector2(500, 500), false)
	assert_array(_data.triggers[0].synced_units).is_equal([0])
	_editor.delete(ScenarioPick.new(ScenarioPick.Kind.UNIT, 0))
	assert_array(_data.triggers[0].synced_units).is_empty()
	_editor.doc.history.undo()
	assert_array(_data.triggers[0].synced_units).is_equal([0])


func test_the_tree_lists_everything() -> void:
	_editor.place_slot(Vector2(100, 100))
	_editor.place_unit(Content.unit("us_acr_scout_plt_1983"), Stance.Side.ENEMY, Vector2(500, 500))
	_editor.place_task(func() -> ScenarioTask: return MoveTask.new(), Vector2(800, 500))
	var tree := _editor.get_node("%SceneTree") as Tree
	var groups := tree.get_root().get_children()
	assert_int(groups[0].get_child_count()).is_equal(1)
	assert_str(groups[1].get_child(0).get_text(0)).is_equal("VICTOR")
	assert_int(groups[1].get_child(0).get_child_count()).is_equal(1)


func test_draw_and_erase() -> void:
	var stroke := DrawingStroke.new()
	stroke.points_m = PackedVector2Array([Vector2(0, 0), Vector2(100, 0)])
	_editor.add_drawing("Draw stroke", stroke)
	assert_int(EraserTool.drawing_at(_data, Vector2(50, 2), 5)).is_equal(0)
	assert_int(EraserTool.drawing_at(_data, Vector2(50, 50), 5)).is_equal(-1)


func test_opening_a_scenario_closes_the_new_scenario_dialog() -> void:
	assert_int(_new_dialogs()).is_equal(0)  # the start-up one went when before_test opened one
	_editor.request_new()
	assert_int(_new_dialogs()).is_equal(1)
	_editor.shell.open_document(
		EditorDocument.new("scenarios", Content.fresh("scenarios", "us_crested_cap"), true)
	)
	await get_tree().process_frame
	assert_int(_new_dialogs()).is_equal(0)


func _new_dialogs() -> int:
	var count := 0
	for w: OCMenuWindow in _editor.find_children("*", "OCMenuWindow", true, false):
		if w.window_title == "New Scenario" and not w.is_queued_for_deletion():
			count += 1
	return count

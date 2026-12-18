extends GdUnitTestSuite

const EDITOR := preload("res://editors/terrain/terrain_editor.tscn")
const DIR := "user://test_editor_content"

var _editor: TerrainEditor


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
	var dir := ProjectSettings.globalize_path(DIR + "/terrains")
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))


func _click(tool: TerrainTool, pos: Vector2, pressed := true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	tool.mouse(e, pos)


func _key(tool: TerrainTool, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	tool.key(e)


func _area_brush() -> String:
	for id: String in _editor.brushes:
		if _editor.brushes[id].feature_type == TerrainBrush.FeatureType.AREA:
			return id
	return ""


func test_draws_an_area_with_undo_and_redo() -> void:
	var tool := _editor.tools[1] as PolylineTool
	_editor.select(tool)
	tool.brush_id = _area_brush()
	for p: Vector2 in [Vector2(100, 100), Vector2(400, 100), Vector2(400, 400)]:
		_click(tool, p)
		_click(tool, p, false)
	_key(tool, KEY_ENTER)
	assert_int(_editor.data.surfaces.size()).is_equal(1)
	assert_int(_editor.data.surfaces[0].points.size()).is_equal(3)
	assert_bool(_editor.doc.dirty()).is_true()
	_editor.doc.history.undo()
	assert_int(_editor.data.surfaces[0].points.size()).is_equal(2)
	_editor.doc.history.redo()
	assert_int(_editor.data.surfaces[0].points.size()).is_equal(3)


func test_an_area_with_too_few_points_is_dropped() -> void:
	var tool := _editor.tools[1] as PolylineTool
	_editor.select(tool)
	tool.brush_id = _area_brush()
	_click(tool, Vector2(100, 100))
	_click(tool, Vector2(100, 100), false)
	_key(tool, KEY_ESCAPE)
	assert_array(_editor.data.surfaces).is_empty()


func test_dragging_a_point_is_one_undo_step() -> void:
	var tool := _editor.tools[4] as LabelTool
	_editor.select(tool)
	_click(tool, Vector2(500, 500))
	_click(tool, Vector2(500, 500), false)
	var label := _editor.data.labels[0]
	_click(tool, Vector2(500, 500))
	var move := InputEventMouseMotion.new()
	tool.mouse(move, Vector2(700, 600))
	_click(tool, Vector2(700, 600), false)
	assert_vector(_editor.data.labels[0].pos).is_equal(Vector2(700, 600))
	_editor.doc.history.undo()
	assert_vector(_editor.data.labels[0].pos).is_equal(Vector2(500, 500))
	assert_str(_editor.data.labels[0].text).is_equal(label.text)


func test_elevation_stroke_raises_and_undoes() -> void:
	var tool := _editor.tools[0] as ElevationTool
	_editor.select(tool)
	var centre := Vector2(1000, 1000)
	var before := _editor.model.elevation_m_at(centre)
	_click(tool, centre)
	_click(tool, centre, false)
	assert_float(_editor.model.elevation_m_at(centre)).is_greater(before)
	_editor.doc.history.undo()
	assert_float(_editor.model.elevation_m_at(centre)).is_equal(before)


func test_save_as_writes_and_reopens() -> void:
	var tool := _editor.tools[3] as PointTool
	for id: String in _editor.brushes:
		if _editor.brushes[id].feature_type == TerrainBrush.FeatureType.POINT:
			tool.brush_id = id
	_editor.select(tool)
	_click(tool, Vector2(300, 300))
	_editor.data.id = "editor_test_map"
	assert_int(Content.save("terrains", _editor.data)).is_equal(OK)
	_editor.doc.mark_saved()
	assert_bool(_editor.doc.dirty()).is_false()
	var back := Content.fresh("terrains", "editor_test_map") as TerrainData
	assert_int(back.points.size()).is_equal(1)
	assert_vector(back.elevation.get_size()).is_equal(_editor.data.elevation.get_size())


func test_ctrl_s_saves_while_the_map_has_focus() -> void:
	_editor.data.id = "editor_key_test"
	_editor.doc.saved_before = true
	_editor.view.grab_focus()
	var key := InputEventKey.new()
	key.keycode = KEY_S
	key.ctrl_pressed = true
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(FileAccess.file_exists(DIR + "/terrains/editor_key_test.json")).is_true()


func test_unsaved_changes_ask_before_going_on() -> void:
	var went := [false]
	_editor.shell.guard(func() -> void: went[0] = true)
	assert_bool(went[0]).is_true()
	_editor.doc.act("x", func() -> void: pass, func() -> void: pass)
	went[0] = false
	_editor.shell.guard(func() -> void: went[0] = true)
	assert_bool(went[0]).is_false()


func test_dragging_an_area_point_undoes_to_where_it_was() -> void:
	var tool := _editor.tools[1] as PolylineTool
	_editor.select(tool)
	tool.brush_id = _area_brush()
	for p: Vector2 in [Vector2(100, 100), Vector2(900, 100), Vector2(900, 900)]:
		_click(tool, p)
		_click(tool, p, false)
	_click(tool, Vector2(900, 900))
	tool.mouse(InputEventMouseMotion.new(), Vector2(1200, 1200))
	_click(tool, Vector2(1200, 1200), false)
	assert_vector(_editor.data.surfaces[0].points[2]).is_equal(Vector2(1200, 1200))
	_editor.doc.history.undo()
	assert_vector(_editor.data.surfaces[0].points[2]).is_equal(Vector2(900, 900))


func test_opening_another_terrain_keeps_the_map() -> void:
	var view := _editor.view
	_editor.shell.open_document(EditorDocument.new("terrains", TerrainEditor.new_terrain({})))
	await get_tree().process_frame
	assert_bool(is_instance_valid(view.map) and view.map.is_inside_tree()).is_true()
	assert_vector(view.to_terrain(view.size * 0.5)).is_not_equal(Vector2.ZERO)


func test_a_drag_redraws_only_its_layer_until_recorded() -> void:
	_editor.refresh_soon(&"Contours")
	_editor.refresh_soon(&"Lines")
	assert_array(_editor.get("_refresh_only") as Array).contains_exactly([&"Contours", &"Lines"])
	_editor.refresh_soon()
	_editor.refresh_soon(&"Contours")  # a full redraw already waits: it stays full
	assert_array(_editor.get("_refresh_only") as Array).is_empty()


func test_settings_refuse_a_shape_out_of_bounds() -> void:
	assert_str(TerrainData.shape_problem(20000, 10000)).is_empty()
	assert_str(TerrainData.shape_problem(3000, 1400)).contains("twice")
	assert_str(TerrainData.shape_problem(21000, 15000)).contains("20000")
	_editor.call("_open_settings", true)
	var fields: Dictionary = _editor.get("_fields")
	var ok: Button = (_editor.get("_settings") as Node).get_node("%OkButton")
	(fields["width_m"] as SpinBox).value = 8000
	(fields["height_m"] as SpinBox).value = 2000
	assert_bool(ok.disabled).is_true()
	(fields["height_m"] as SpinBox).value = 4000
	assert_bool(ok.disabled).is_false()

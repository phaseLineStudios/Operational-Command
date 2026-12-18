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
	var tool := _editor.tools[2] as PolylineTool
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
	var tool := _editor.tools[2] as PolylineTool
	_editor.select(tool)
	tool.brush_id = _area_brush()
	_click(tool, Vector2(100, 100))
	_click(tool, Vector2(100, 100), false)
	_key(tool, KEY_ESCAPE)
	assert_array(_editor.data.surfaces).is_empty()


func test_dragging_a_point_is_one_undo_step() -> void:
	var tool := _editor.tools[5] as LabelTool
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
	var tool := _editor.tools[1] as ElevationTool
	_editor.select(tool)
	var centre := Vector2(1000, 1000)
	var before := _editor.model.elevation_m_at(centre)
	_click(tool, centre)
	_click(tool, centre, false)
	assert_float(_editor.model.elevation_m_at(centre)).is_greater(before)
	_editor.doc.history.undo()
	assert_float(_editor.model.elevation_m_at(centre)).is_equal(before)


func test_save_as_writes_and_reopens() -> void:
	var tool := _editor.tools[4] as PointTool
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
	var tool := _editor.tools[2] as PolylineTool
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
	_editor.settings.open(true)
	var fields := _editor.settings.fields
	var ok: Button = _editor.settings.window.get_node("%OkButton")
	(fields["width_m"] as SpinBox).value = 8000
	(fields["height_m"] as SpinBox).value = 2000
	assert_bool(ok.disabled).is_true()
	(fields["height_m"] as SpinBox).value = 4000
	assert_bool(ok.disabled).is_false()


func _drag(tool: TerrainTool, path: Array[Vector2]) -> void:
	_click(tool, path[0])
	for p: Vector2 in path.slice(1):
		var move := InputEventMouseMotion.new()
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		tool.mouse(move, p)
	_click(tool, path[-1], false)


func _point_brush() -> String:
	return "building"


func test_freehand_and_rectangle_areas_are_one_step_each() -> void:
	var tool := _editor.tools[2] as PolylineTool
	_editor.select(tool)
	tool.brush_id = _area_brush()
	tool.mode = PolylineTool.Mode.FREEHAND
	var stroke: Array[Vector2] = []
	for i in 40:  # round a circle of 300 m
		stroke.append(Vector2(1000, 1000) + Vector2.from_angle(TAU * i / 40) * 300)
	_drag(tool, stroke)
	assert_int(_editor.data.surfaces.size()).is_equal(1)
	assert_int(_editor.data.surfaces[0].points.size()).is_greater(4)
	tool.mode = PolylineTool.Mode.RECTANGLE
	_drag(tool, [Vector2(200, 1400), Vector2(800, 1800)])
	assert_int(_editor.data.surfaces.size()).is_equal(2)
	var box := _editor.data.surfaces[1].points
	assert_array(Array(box)).contains_exactly(
		[Vector2(200, 1400), Vector2(800, 1400), Vector2(800, 1800), Vector2(200, 1800)]
	)
	_editor.doc.history.undo()
	_editor.doc.history.undo()
	assert_array(_editor.data.surfaces).is_empty()


func test_a_click_on_a_side_inserts_a_point() -> void:
	var tool := _editor.tools[3] as PolylineTool
	_editor.select(tool)
	tool.brush_id = "primary_road"
	for p: Vector2 in [Vector2(100, 1000), Vector2(1900, 1000)]:
		_click(tool, p)
		_click(tool, p, false)
	_click(tool, Vector2(1000, 1000))
	_click(tool, Vector2(1000, 1000), false)
	assert_array(Array(_editor.data.lines[0].points)).is_equal(
		[Vector2(100, 1000), Vector2(1000, 1000), Vector2(1900, 1000)]
	)
	assert_float(tool.width_for("primary_road")).is_equal(10.0)


func test_scatter_keeps_its_spacing_and_undoes_in_one_step() -> void:
	var tool := _editor.tools[4] as PointTool
	_editor.select(tool)
	tool.brush_id = _point_brush()
	tool.mode = PointTool.Mode.SCATTER
	tool.radius_m = 200
	tool.spacing_m = 40
	_drag(tool, [Vector2(1000, 1000), Vector2(1100, 1000), Vector2(1200, 1000)])
	var points := _editor.data.points
	assert_int(points.size()).is_greater(3)
	for a in points:
		for b in points:
			if a != b:
				assert_float(a.pos.distance_to(b.pos)).is_greater_equal(40.0)
	_editor.doc.history.undo()
	assert_array(_editor.data.points).is_empty()


func test_points_along_a_path_follow_its_turns() -> void:
	var spots := PointTool.along(
		PackedVector2Array([Vector2(0, 0), Vector2(100, 0), Vector2(100, 100)]), 50.0
	)
	(
		assert_array(spots)
		. is_equal(
			[
				Vector3(0, 0, 0),
				Vector3(50, 0, 0),
				Vector3(100, 0, 0),
				Vector3(100, 50, 90),
				Vector3(100, 100, 90),
			]
		)
	)


func test_select_moves_changes_and_deletes_with_undo() -> void:
	var place := _editor.tools[4] as PointTool
	_editor.select(place)
	place.brush_id = _point_brush()
	for p: Vector2 in [Vector2(500, 500), Vector2(1500, 1500)]:
		_click(place, p)
		_click(place, p, false)
	var tool := _editor.tools[0] as TerrainSelectTool
	_editor.select(tool)
	_drag(tool, [Vector2(500, 500), Vector2(700, 600)])
	assert_vector(_editor.data.points[0].pos).is_equal(Vector2(700, 600))
	tool.change_picked("Change label", _labelled(tool.picked[0] as TerrainPoint, "Kirche"))
	assert_str(_editor.data.points[0].label).is_equal("Kirche")
	_editor.doc.history.undo()
	_editor.doc.history.undo()
	assert_vector(_editor.data.points[0].pos).is_equal(Vector2(500, 500))
	assert_str(_editor.data.points[0].label).is_empty()
	_drag(tool, [Vector2(100, 100), Vector2(1900, 1900)])  # a box round both
	assert_int(tool.picked.size()).is_equal(2)
	_key(tool, KEY_DELETE)
	assert_array(_editor.data.points).is_empty()
	_editor.doc.history.undo()
	assert_int(_editor.data.points.size()).is_equal(2)


func _labelled(p: TerrainPoint, text: String) -> TerrainPoint:
	var out := TerrainSelectTool.copy_of(p) as TerrainPoint
	out.label = text
	return out


func test_undoing_a_mixed_delete_puts_each_back_in_its_own_list() -> void:
	var label := TerrainLabel.new()
	label.id = 1
	label.text = "Hof"
	label.pos = Vector2(500, 500)
	_editor.data.labels.append(label)
	var line := TerrainLine.new()
	line.id = 2
	line.brush_id = "primary_road"
	line.points = PackedVector2Array([Vector2(100, 1500), Vector2(1900, 1500)])
	_editor.data.lines.append(line)
	var tool := _editor.tools[0] as TerrainSelectTool
	_editor.select(tool)
	tool.picked.assign([label, line])
	_key(tool, KEY_DELETE)
	assert_array(_editor.data.labels).is_empty()
	assert_array(_editor.data.lines).is_empty()
	_editor.doc.history.undo()
	assert_int(_editor.data.labels.size()).is_equal(1)
	assert_int(_editor.data.lines.size()).is_equal(1)


func test_edits_of_two_features_undo_one_at_a_time() -> void:
	var place := _editor.tools[4] as PointTool
	_editor.select(place)
	place.brush_id = _point_brush()
	for p: Vector2 in [Vector2(500, 500), Vector2(1500, 1500)]:
		_click(place, p)
		_click(place, p, false)
	var tool := _editor.tools[0] as TerrainSelectTool
	_editor.select(tool)
	for i in 2:
		tool.picked.assign([_editor.data.points[i]])
		var turned := TerrainSelectTool.copy_of(tool.picked[0]) as TerrainPoint
		turned.rot = 45
		tool.change_picked("Turn", turned)
	_editor.doc.history.undo()
	assert_float(_editor.data.points[0].rot).is_equal(45.0)
	assert_float(_editor.data.points[1].rot).is_equal(0.0)


func test_the_nav_map_shows_where_units_can_go() -> void:
	var overlay: PathGridOverlay = _editor.view.map.get_node("Terrain/PathGrid")
	_editor.show_nav(Mobility.Profile.WHEELED)
	assert_object(overlay.grid).is_not_null()
	assert_int(overlay.grid.profile).is_equal(Mobility.Profile.WHEELED)
	_editor.show_nav(-1)
	assert_object(overlay.grid).is_null()

extends GdUnitTestSuite

var _table: HQTable


func before() -> void:
	var scene: PackedScene = load("res://ui/table/hq_table.tscn")
	_table = scene.instantiate()
	add_child(_table)
	await _table.loaded
	while _table.mission.triggers.current_dialog():  # the scenario's opening dialogs
		_table.mission.triggers.close_dialog()


func after() -> void:
	_table.free()


func test_map_sheet_keeps_the_terrain_aspect() -> void:
	var plane := _table.map.mesh.mesh as PlaneMesh
	var sheet := _table.map.map.size
	assert_float(plane.size.x / plane.size.y).is_equal_approx(sheet.x / sheet.y, 0.01)


func test_terrain_screen_round_trip() -> void:
	var camera := get_viewport().get_camera_3d()
	var p := Vector2(1500, 900)
	var screen := camera.unproject_position(_table.map.terrain_to_world(p))
	assert_vector(_table.map.screen_to_terrain(screen)).is_equal_approx(p, Vector2.ONE * 2.0)
	assert_bool(_table.map.screen_to_terrain(Vector2(-5000, -5000)).is_finite()).is_false()


func test_door_bulb_and_baked_light_survive_editor_saves() -> void:
	var bulb: OmniLight3D = _table.get_node("StaticObjects/DoorBulb/Light")
	assert_float(bulb.light_energy).is_equal_approx(0.3, 0.001)
	assert_bool(bulb.shadow_enabled).is_false()
	var baked: LightmapGI = _table.get_node("BakedLight")
	assert_object(baked.light_data).is_not_null()


func test_fog_follows_visibility() -> void:
	assert_float(SkyController.fog_density(0.0)).is_equal_approx(0.3, 0.0001)
	assert_float(SkyController.fog_density(750.0)).is_equal_approx(0.035, 0.0001)
	assert_float(SkyController.fog_density(10000.0)).is_equal(0.0)


func test_pen_is_picked_up_and_snaps_back() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hand: PropHand = _table.get_node("%ObjectController")
	var pen: TableProp = _table.get_node("%PenRed")
	var start := pen.global_position
	var at := get_viewport().get_camera_3d().unproject_position(pen.global_position)
	_click(at, MOUSE_BUTTON_LEFT, true)
	_click(at, MOUSE_BUTTON_LEFT, false)
	assert_object(hand.held()).is_same(pen)  # a toggle prop stays in hand on release
	pen.global_position += Vector3(0.1, 0.0, 0.0)
	_click(at, MOUSE_BUTTON_RIGHT, true)
	assert_object(hand.held()).is_null()
	# it settled a little after the origin was taken
	assert_vector(pen.global_position).is_equal_approx(start, Vector3.ONE * 0.01)


func test_clock_model_has_its_keys_and_display() -> void:
	var clock := _table.clock
	var skeleton := clock.timer.find_children("*", "Skeleton3D")[0] as Skeleton3D
	for bone in clock.button_bones:
		assert_int(skeleton.find_bone(bone)).override_failure_message(bone).is_not_negative()
	var mesh := clock.timer.find_children("*", "MeshInstance3D")[0] as MeshInstance3D
	var lcd := mesh.get_surface_override_material(clock.lcd_surface_index) as BaseMaterial3D
	assert_object(lcd).is_not_null()
	assert_object(lcd.albedo_texture).is_instanceof(ViewportTexture)


func test_turned_pages_bend_at_the_jaw_and_clear_the_clip() -> void:
	var doc: TableProp = _table.get_node("%BriefingDoc")
	var board := doc.get_node("Mesh").get_child(0) as MeshInstance3D
	var mesh := board.mesh as ArrayMesh
	var page: PackedVector3Array = mesh.surface_get_arrays(TableProp.PAPER_SURFACE)[0]
	var clip: PackedVector3Array = mesh.surface_get_arrays(TableDocuments.CLIP_SURFACE)[0]
	var jaw := -INF
	for v in clip:
		if v.y < page[0].y + 0.003:
			jaw = maxf(jaw, v.z)
	var near := -INF
	for v in page:
		near = maxf(near, v.z)
	var sheets := board.get_children().filter(func(c: Node) -> bool: return c is PageFlip)
	assert_int(sheets.size()).is_equal(2)  # the page turning and the pile at rest
	for sheet: PageFlip in sheets:
		var hinge := jaw + TableDocuments.HINGE_AHEAD_M
		assert_float(sheet.position.z).is_equal_approx(hinge, 0.0001)
		assert_float(sheet.mesh.get_aabb().size.z).is_equal_approx(near - hinge, 0.0001)
		var board_verts: PackedVector3Array = mesh.surface_get_arrays(0)[0]
		var slab := AABB(board_verts[0] - sheet.position, Vector3.ZERO)
		for v in board_verts:
			slab = slab.expand(v - sheet.position)
		# turned pages are folded to the back, on the table or held up
		var pose := sheet.rest_points()
		for v in clip:  # it passes over every point of the clip
			var q := v - sheet.position
			if q.z < -0.0005 and q.y > 0.0:
				assert_float(_height_at(pose, q.z)).is_greater(q.y)
		for p in pose.slice(4):  # never through the board
			var inside := (
				p.x > slab.position.z
				and p.x < slab.end.z
				and p.y > slab.position.y
				and p.y < -0.0005
			)
			assert_bool(inside).override_failure_message("through the board: %s" % p).is_false()
		var last := pose[pose.size() - 1]  # and end flat against the board's back
		assert_float(last.y).is_between(slab.position.y - 0.004, slab.position.y)
		assert_float(last.x).is_greater(0.0)  # running down the back, not off past the top
		assert_bool(sheet.visible).is_false()  # nothing turned over yet


func test_protractor_is_cut_through_where_its_holes_are() -> void:
	var pp: ProtractorPrint = _table.get_node("%ProtractorPrint")
	await get_tree().process_frame  # the plate is cut a frame after the map loads
	var mi: MeshInstance3D = (
		_table
		. get_node("%Protractor")
		. get_node("Mesh")
		. find_children("*", "MeshInstance3D", true, false)[0]
	)
	var plate := ArrayMesh.new()
	plate.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(0))
	var faces := plate.get_faces()
	# straight down through the pin hole, the centre hole, a corner and a roamer: no plastic;
	# through the mil scale: plastic
	for at: Array in [
		[Vector2(0.5, 0.23), false],
		[Vector2(0.5, 0.5), false],
		[Vector2(0.002, 0.002), false],
		[Vector2(0.7, 0.7), false],
		[Vector2(0.5, 0.03), true],
	]:
		var uv: Vector2 = at[0]
		var p := pp.uv_to_local(uv)
		var hit := _ray_hits(faces, p + Vector3.UP, Vector3.DOWN)
		assert_bool(hit).override_failure_message("plastic at %s" % uv).is_equal(at[1])
	var prop: TableProp = _table.get_node("%Protractor")
	assert_object(prop.footprint).is_not_null()


func _ray_hits(faces: PackedVector3Array, from: Vector3, dir: Vector3) -> bool:
	for i in range(0, faces.size(), 3):
		if (
			Geometry3D.ray_intersects_triangle(from, dir, faces[i], faces[i + 1], faces[i + 2])
			!= null
		):
			return true
	return false


func test_drop_marker_shows_where_a_carried_prop_lands() -> void:
	var marker := DropMarker.new()
	add_child(marker)
	var prop: TableProp = _table.get_node("%Protractor")
	marker.track(prop)
	assert_bool(marker.visible).is_true()
	assert_float(marker.global_position.x).is_equal_approx(prop.global_position.x, 0.001)
	assert_float(marker.global_position.z).is_equal_approx(prop.global_position.z, 0.001)
	assert_float(marker.global_position.y + marker.size.y / 2.0).is_less(prop.global_position.y)
	var box := ((prop.get_node("Collision") as CollisionShape3D).shape as BoxShape3D).size
	assert_float(marker.size.x).is_equal_approx(box.x + 2.0 * DropMarker.MARGIN_M, 0.001)
	marker.track(null)
	assert_bool(marker.visible).is_false()
	marker.free()


func test_field_manual_holds_the_guide_and_turns_its_leaves() -> void:
	var chapters := FieldManual.load_guide()
	assert_int(chapters.size()).is_greater(5)
	assert_str("\n".join(chapters[0])).contains("FIELD REFERENCE")
	var book: FieldManual = _table.get_node("%FieldManual")
	await get_tree().process_frame
	var spreads := book.spread_count()
	assert_int(spreads).is_greater(3)
	book.turn(1)  # on the table: no leaf to animate
	assert_int(book.spread).is_equal(1)
	book.turn(-5)
	assert_int(book.spread).is_equal(0)
	book.turn(spreads + 3)
	assert_int(book.spread).is_equal(spreads - 1)
	book.turn(-spreads)


## The pose's height where it first reaches [param z] going back from the hinge.
func _height_at(pose: PackedVector2Array, z: float) -> float:
	for i in pose.size() - 1:
		if pose[i + 1].x <= z:
			return lerpf(pose[i].y, pose[i + 1].y, inverse_lerp(pose[i].x, pose[i + 1].x, z))
	return -INF


func _click(at: Vector2, button: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)  # already in viewport space, past the window stretch


func test_mission_waits_for_the_clock() -> void:
	var world := _table.mission.world
	assert_int(world.state).is_equal(SimWorld.State.PAUSED)
	_table.clock.set_speed(TableClock.Speed.DOUBLE)
	assert_int(world.state).is_equal(SimWorld.State.RUNNING)
	assert_float(world.time_scale).is_equal(2.0)
	_table.clock.set_speed(TableClock.Speed.PAUSED)
	assert_int(world.state).is_equal(SimWorld.State.PAUSED)


func test_counters_mark_own_units_and_first_contacts() -> void:
	var world := _table.mission.world
	var own := world.units.filter(func(u: SimUnit) -> bool: return u.playable)
	assert_int(_counters().size()).is_equal(own.size())
	var enemy: SimUnit = world.active_on(Stance.Side.ENEMY)[0]
	world.events.contact_gained.emit(own[0], enemy)
	world.events.contact_gained.emit(own[1], enemy)  # already marked
	var marks := _counters().filter(
		func(c: UnitCounter) -> bool: return c.affiliation == MilSymbol.Affiliation.ENEMY
	)
	assert_int(marks.size()).is_equal(1)
	var at := _table.map.terrain_to_world(enemy.position_m)
	assert_float((marks[0] as UnitCounter).global_position.distance_to(at)).is_less(0.1)


func test_counters_from_the_drawer_reach_the_triggers() -> void:
	var dialog: CounterDialog = _table.get_node("UI/CounterDialog")
	dialog.create_requested.emit(
		MilSymbol.Affiliation.ENEMY, UnitData.Kind.ARMOR, UnitData.Size.COMPANY, "TANKS"
	)
	assert_int(_table.mission.triggers.counters).is_equal(1)


func _counters() -> Array[UnitCounter]:
	var out: Array[UnitCounter] = []
	for node in _table.get_node("%PhysicsObjects").get_children():
		if node is UnitCounter:
			out.append(node)
	return out


# Map space to the face of an eraser lying square at ([param x], [param z]) on the map.
static func _eraser_at(x: float, z: float) -> Transform3D:
	return Transform3D(Basis(), -Vector3(x, MapDrawing.LIFT, z))


func test_eraser_rubs_out_under_its_face_and_splits_a_stroke() -> void:
	var drawing: MapDrawing = _table.get_node("Controllers/Drawing")
	var line := PackedVector2Array()
	for i in 21:
		line.append(Vector2(i * 0.01, 0.0))
	drawing._strokes = [line]
	drawing._inks = [Color.RED]
	var face := Vector2(0.013, 0.035)  # a long eraser lying across the line
	assert_bool(drawing._erase(_eraser_at(0.1, 0.03), face)).is_true()  # its end still reaches
	assert_int(drawing.stroke_count()).is_equal(2)
	assert_int(drawing._strokes[0].size() + drawing._strokes[1].size()).is_equal(18)  # 3 cm
	assert_bool(drawing._erase(_eraser_at(0.05, 0.0), face)).is_true()
	assert_int(drawing.stroke_count()).is_equal(3)
	assert_bool(drawing._erase(_eraser_at(0.0, 0.1), face)).is_false()  # off the lines
	assert_int(drawing.stroke_count()).is_equal(3)
	var turned := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO) * _eraser_at(0.15, 0.0)
	assert_bool(drawing._erase(turned, face)).is_true()  # along the line: 7 cm go
	var left := 0
	for s in drawing._strokes:
		left += s.size()
	assert_int(left).is_equal(18 - 3 - 7)


func test_clicks_on_the_paper_find_the_page_point() -> void:
	var doc: TableProp = _table.get_node("%IntelDoc")
	var mi: MeshInstance3D = null
	for child in doc.get_node("Mesh").get_children():
		if child is MeshInstance3D:
			mi = child
	var arrays := (mi.mesh as ArrayMesh).surface_get_arrays(TableProp.PAPER_SURFACE)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var centre := Vector3.ZERO
	var uv_centre := Vector2.ZERO
	for i in verts.size():
		centre += verts[i] / verts.size()
		uv_centre += uvs[i] / uvs.size()
	var at := mi.to_global(centre)
	assert_vector(doc._paper_uv({"position": at})).is_equal_approx(uv_centre, Vector2(0.01, 0.01))
	var beside := at + doc.global_basis.x * 0.5
	assert_bool(doc._paper_uv({"position": beside}).is_finite()).is_false()


func test_a_pen_draws_where_its_tip_touches_the_map() -> void:
	var drawing: MapDrawing = _table.get_node("Controllers/Drawing")
	var hand: PropHand = _table.get_node("%ObjectController")
	var pen: TableProp = _table.get_node("%PenBlack")
	var mesh := _table.map.mesh
	hand._held = pen
	pen.pick_up()
	hand.press_plane = Plane(
		mesh.global_basis.y.normalized(), mesh.to_global(Vector3(0.0, MapDrawing.LIFT, 0.0))
	)
	var tip_at := func(local: Vector3) -> void:
		pen.global_position = mesh.to_global(local) - pen.global_basis * pen.anchor_offset
	tip_at.call(Vector3(0.05, MapDrawing.LIFT + 0.01, 0.02))  # held up: no ink
	drawing._drawing = true
	drawing._current.clear()
	await get_tree().process_frame
	assert_int(drawing._current.size()).is_equal(0)
	tip_at.call(Vector3(0.05, MapDrawing.LIFT, 0.02))  # on the map
	await get_tree().process_frame
	assert_int(drawing._current.size()).is_equal(1)
	assert_vector(drawing._current[0]).is_equal_approx(Vector2(0.05, 0.02), Vector2.ONE * 1e-4)
	drawing._drawing = false
	drawing._current.clear()
	hand.let_go()


func test_a_held_pen_marks_the_spot_straight_below_its_tip() -> void:
	var drawing: MapDrawing = _table.get_node("Controllers/Drawing")
	var hand: PropHand = _table.get_node("%ObjectController")
	var pen: TableProp = _table.get_node("%PenRed")
	var mesh := _table.map.mesh
	hand._held = pen
	pen.pick_up()
	pen.global_position = (
		mesh.to_global(Vector3(0.03, 0.02, -0.01)) - pen.global_basis * pen.anchor_offset
	)
	await get_tree().process_frame
	assert_bool(drawing._aim.visible).is_true()
	var body := pen.find_children("*", "GeometryInstance3D", true, false)[0] as GeometryInstance3D
	assert_int(body.cast_shadow).is_equal(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_vector(drawing._aim.position).is_equal_approx(
		Vector3(0.03, MapDrawing.LIFT + 0.0001, -0.01), Vector3.ONE * 1e-4
	)
	pen.global_position = mesh.to_global(Vector3(5.0, 0.02, 0.0))  # off the sheet: nothing
	await get_tree().process_frame
	assert_bool(drawing._aim.visible).is_false()
	hand.let_go()
	await get_tree().process_frame
	assert_bool(drawing._aim.visible).is_false()
	assert_int(body.cast_shadow).is_equal(GeometryInstance3D.SHADOW_CASTING_SETTING_ON)

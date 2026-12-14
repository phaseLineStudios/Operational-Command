extends GdUnitTestSuite

var _table: HQTable


func before() -> void:
	var scene: PackedScene = load("res://ui/table/hq_table.tscn")
	_table = scene.instantiate()
	add_child(_table)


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


func _click(at: Vector2, button: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = at
	e.global_position = at
	get_viewport().push_input(e)

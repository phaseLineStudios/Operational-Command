extends GdUnitTestSuite
## Terrain brushes, how the map draws their lines, and the sheet around the map.


func test_dash_patterns_cover_the_line_in_runs_and_dots() -> void:
	var dashes := LineLayer.pattern_runs(25.0, PackedFloat32Array([6.0, 4.0]))
	assert_array(dashes).contains_exactly([Vector2(0, 6), Vector2(10, 16), Vector2(20, 25)])
	var dash_dot := LineLayer.pattern_runs(20.0, PackedFloat32Array([10.0, 3.0, 0.0, 3.0]))
	assert_array(dash_dot).contains_exactly([Vector2(0, 10), Vector2(13, 13), Vector2(16, 20)])
	assert_array(LineLayer.pattern_runs(7.0, PackedFloat32Array())).contains_exactly(
		[Vector2(0, 7)]
	)
	# an odd pattern repeats twice (as in SVG): dash 6, gap 3, dot, gap 6, dash 3, gap 0 ...
	var odd := LineLayer.pattern_runs(30.0, PackedFloat32Array([6.0, 3.0, 0.0]))
	var expected := [
		Vector2(0, 6), Vector2(9, 9), Vector2(15, 18), Vector2(18, 24), Vector2(27, 27)
	]
	assert_array(odd).contains_exactly(expected)
	# a pattern with no length would never end: it draws solid
	assert_array(LineLayer.pattern_runs(7.0, PackedFloat32Array([0.0, 0.0]))).contains_exactly(
		[Vector2(0, 7)]
	)


func test_every_brush_loads_with_what_it_draws() -> void:
	var brushes := Content.all_brushes()
	assert_int(brushes.size()).is_greater_equal(30)
	for id in brushes:
		var b := brushes[id]
		assert_str(b.legend_title).override_failure_message(id).is_not_empty()
		if b.feature_type == TerrainBrush.FeatureType.POINT:  # a symbol, a label or both
			var shows := b.symbol != null or b.label_elevation or b.point_label != ""
			assert_bool(shows).override_failure_message(id + " shows nothing").is_true()
		elif b.draw_mode == TerrainBrush.DrawMode.SYMBOL_TILED:
			assert_object(b.symbol).override_failure_message(id + " has no symbol").is_not_null()
		if b.draw_mode == TerrainBrush.DrawMode.PATTERN:
			assert_int(b.dash_pattern.size()).override_failure_message(id).is_greater_equal(2)


func test_corner_coordinates_read_in_degrees_minutes_seconds() -> void:
	assert_str(MapFrame.dms(50.55, "N")).is_equal("50°33'00\"N")
	assert_str(MapFrame.dms(9.7283, "E")).is_equal("9°43'42\"E")
	assert_str(MapFrame.dms(9.99999, "E")).is_equal("10°00'00\"E")


func test_point_labels_name_elevation_and_obstruction_height() -> void:
	var mast := TerrainBrush.new()
	mast.label_elevation = true
	mast.height_m = 60.0
	assert_array(Array(PointLayer.label_lines(mast, 326.4))).contains_exactly(["386", "(60)"])
	var water := TerrainBrush.new()
	water.label_elevation = true
	water.label_format = "(%d)"
	assert_array(Array(PointLayer.label_lines(water, 89.0))).contains_exactly(["(89)"])
	var tower := TerrainBrush.new()
	tower.point_label = "Tower"
	assert_array(Array(PointLayer.label_lines(tower, 300.0))).contains_exactly(["Tower"])


func test_screens_take_the_printers_angles() -> void:
	assert_float(SurfaceLayer.screen_angle(Color(0.6, 0.6, 0.6))).is_equal_approx(PI / 4.0, 0.001)
	assert_float(SurfaceLayer.screen_angle(Color(0.55, 0.2, 0.19))).is_equal_approx(
		deg_to_rad(75.0), 0.001
	)
	assert_float(SurfaceLayer.screen_angle(Color(0.7, 0.84, 0.95))).is_equal_approx(
		deg_to_rad(15.0), 0.001
	)


func test_a_ring_round_a_hollow_is_ticked_inward_and_a_hill_is_not() -> void:
	var t := TerrainData.new()
	t.width_m = 200
	t.height_m = 200
	t.elevation_resolution_m = 10
	var img := Image.create(21, 21, false, Image.FORMAT_RF)
	for y in 21:
		for x in 21:
			img.set_pixel(x, y, Color(Vector2(x - 10, y - 10).length() * 2.0, 0, 0))
	t.elevation = img
	var model := TerrainModel.new(t, {} as Dictionary[String, TerrainBrush])
	var ring := PackedVector2Array()
	for i in 33:
		ring.append(Vector2(100, 100) + Vector2.RIGHT.rotated(TAU * i / 32.0) * 50.0)
	ring[32] = ring[0]
	var ticks := ContourLayer.depression_ticks(ring, model, 12.0, 3.0)
	assert_int(ticks.size()).is_greater(10)
	# every tick points to the hollow in the middle
	for i in range(0, ticks.size(), 2):
		var c := Vector2(100, 100)
		assert_float(ticks[i + 1].distance_to(c)).is_less(ticks[i].distance_to(c))
	for y in 21:  # turn it into a hill: no ticks
		for x in 21:
			img.set_pixel(x, y, Color(40.0 - Vector2(x - 10, y - 10).length() * 2.0, 0, 0))
	t.elevation = img
	assert_int(ContourLayer.depression_ticks(ring, model, 12.0, 3.0).size()).is_equal(0)

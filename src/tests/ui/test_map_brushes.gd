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


func test_every_brush_loads_with_the_symbol_it_needs() -> void:
	var brushes := Content.all_brushes()
	assert_int(brushes.size()).is_greater_equal(30)
	for id in brushes:
		var b := brushes[id]
		assert_str(b.legend_title).override_failure_message(id).is_not_empty()
		var tiled := b.draw_mode == TerrainBrush.DrawMode.SYMBOL_TILED
		if tiled or b.feature_type == TerrainBrush.FeatureType.POINT:
			assert_object(b.symbol).override_failure_message(id + " has no symbol").is_not_null()
		if b.draw_mode == TerrainBrush.DrawMode.PATTERN:
			assert_int(b.dash_pattern.size()).override_failure_message(id).is_greater_equal(2)


func test_corner_coordinates_read_in_degrees_minutes_seconds() -> void:
	assert_str(MapFrame.dms(50.55, "N")).is_equal("50°33'00\"N")
	assert_str(MapFrame.dms(9.7283, "E")).is_equal("9°43'42\"E")
	assert_str(MapFrame.dms(9.99999, "E")).is_equal("10°00'00\"E")

extends GdUnitTestSuite
## Terrain brushes and how the map draws their lines.


func test_dash_patterns_cover_the_line_in_runs_and_dots() -> void:
	var dashes := LineLayer.pattern_runs(25.0, PackedFloat32Array([6.0, 4.0]))
	assert_array(dashes).contains_exactly([Vector2(0, 6), Vector2(10, 16), Vector2(20, 25)])
	var dash_dot := LineLayer.pattern_runs(20.0, PackedFloat32Array([10.0, 3.0, 0.0, 3.0]))
	assert_array(dash_dot).contains_exactly([Vector2(0, 10), Vector2(13, 13), Vector2(16, 20)])
	assert_array(LineLayer.pattern_runs(7.0, PackedFloat32Array())).contains_exactly(
		[Vector2(0, 7)]
	)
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

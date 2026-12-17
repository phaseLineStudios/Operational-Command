extends GdUnitTestSuite


# A 1 km square at 10 m samples with the given round hills: [centre x, centre y, height, radius].
func _terrain(hills: Array) -> TerrainData:
	var t := TerrainData.new()
	t.width_m = 1000
	t.height_m = 1000
	t.elevation_resolution_m = 10
	t.fit_elevation()
	var img := t.elevation
	for y in img.get_height():
		for x in img.get_width():
			var e := 0.0
			for hill: Array in hills:
				var cx: float = hill[0]
				var cy: float = hill[1]
				var c := Vector2(cx, cy)
				var r: float = hill[3]
				var top: float = hill[2]
				e = maxf(e, top * maxf(0.0, 1.0 - Vector2(x * 10, y * 10).distance_to(c) / r))
			img.set_pixel(x, y, Color(e, 0, 0))
	return t


func test_two_hills_are_found_highest_first() -> void:
	var t := _terrain([[300.0, 300.0, 40.0, 200.0], [700.0, 600.0, 60.0, 200.0]])
	var s := SpotHeights.summits(t, 200.0, 2.0)
	assert_int(s.size()).is_equal(2)
	assert_vector(s[0]).is_equal(Vector2(700, 600))
	assert_vector(s[1]).is_equal(Vector2(300, 300))


func test_flat_ground_and_edges_have_no_summit() -> void:
	assert_int(SpotHeights.summits(_terrain([]), 200.0, 2.0).size()).is_equal(0)
	# a hill centred on the map's edge rises off the sheet
	(
		assert_int(SpotHeights.summits(_terrain([[0.0, 500.0, 50.0, 300.0]]), 200.0, 2.0).size())
		. is_equal(0)
	)


func test_a_bump_lower_than_the_rise_is_not_a_summit() -> void:
	var t := _terrain([[500.0, 500.0, 1.0, 200.0]])
	assert_int(SpotHeights.summits(t, 200.0, 2.0).size()).is_equal(0)


func test_a_road_ending_on_another_is_a_junction() -> void:
	var t := _terrain([])
	for pts: PackedVector2Array in [
		PackedVector2Array([Vector2(100, 500), Vector2(900, 500)]),  # through road
		PackedVector2Array([Vector2(400, 100), Vector2(400, 499)]),  # ends on it: a T
		PackedVector2Array([Vector2(700, 100), Vector2(700, 300)]),  # ends in a field
	]:
		var l := TerrainLine.new()
		l.brush_id = "secondary_road"
		l.points = pts
		t.lines.append(l)
	var brushes: Dictionary[String, TerrainBrush] = {
		"secondary_road": Content.brush("secondary_road")
	}
	var j := SpotHeights.junctions(TerrainModel.new(t, brushes))
	assert_array(Array(j)).contains_exactly([Vector2(400, 499)])

extends GdUnitTestSuite


# A cone: height falls off from the centre of a 21 x 21 sample grid (10 m apart).
func _cone() -> TerrainData:
	var t := TerrainData.new()
	t.width_m = 200
	t.height_m = 200
	t.elevation_resolution_m = 10
	t.contour_interval_m = 10
	t.base_elevation_m = 300
	t.elevation = Image.create_empty(21, 21, false, Image.FORMAT_RF)
	for y in 21:
		for x in 21:
			var h := maxf(0.0, 45.0 - Vector2(x - 10, y - 10).length() * 5.0)
			t.elevation.set_pixel(x, y, Color(h, 0, 0))
	return t


func test_cone_gives_one_closed_ring_per_level() -> void:
	var c := Contours.build(_cone(), 0.0, 0)
	assert_array(c.keys()).contains_exactly([300, 310, 320, 330, 340])
	for elev: int in [310, 320, 330, 340]:
		assert_int(c[elev].size()).is_equal(1)
		var ring: PackedVector2Array = c[elev][0]
		assert_vector(ring[0]).is_equal_approx(ring[ring.size() - 1], Vector2.ONE * 0.001)
		# Radius in samples is (45 - (elev - 300)) / 5, ten metres per sample.
		var r := (45.0 - (elev - 300)) / 5.0 * 10.0
		for p in ring:
			assert_float(p.distance_to(Vector2(100, 100))).is_between(r - 6.0, r + 6.0)


func test_flat_map_has_no_lines() -> void:
	var t := _cone()
	t.elevation.fill(Color(5, 0, 0))
	for lines: Array in Contours.build(t).values():
		assert_array(lines).is_empty()


func test_smooth_keeps_open_ends_and_closes_loops() -> void:
	var open := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10)])
	var s := Contours.smooth(open, 2.0, 2)
	assert_vector(s[0]).is_equal(Vector2(0, 0))
	assert_vector(s[s.size() - 1]).is_equal(Vector2(10, 10))
	var loop := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(0, 0)])
	var l := Contours.smooth(loop, 2.0, 1)
	assert_vector(l[0]).is_equal(l[l.size() - 1])


func test_real_maps_build_quickly() -> void:
	var content: ContentService = auto_free(ContentService.new())
	for t in content.all_terrains():
		var start := Time.get_ticks_msec()
		var c := Contours.build(t)
		var ms := Time.get_ticks_msec() - start
		# fulda_gap's heightmap is flat (0-1 m), as it was in the old game.
		if t.id != "fulda_gap":
			assert_bool(c.is_empty()).override_failure_message("%s: no contours" % t.id).is_false()
		assert_int(ms).override_failure_message("%s took %d ms" % [t.id, ms]).is_less(3000)

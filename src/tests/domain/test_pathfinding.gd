extends GdUnitTestSuite
## A 1000 x 1000 m map: a river (x 400-600) crossed by one bridge at y 500.

var _brushes: Dictionary[String, TerrainBrush] = {}


func before_test() -> void:
	_brushes = {
		"water": _brush(TerrainBrush.FeatureType.AREA, 0.0, 0.8),
		"woods": _brush(TerrainBrush.FeatureType.AREA, 2.0, 1.0, 2),
		"field": _brush(TerrainBrush.FeatureType.AREA, 1.5, 1.0, 1),
		"bridge": _brush(TerrainBrush.FeatureType.LINEAR, 0.6, 0.5, 3, 40.0),
		"creek": _brush(TerrainBrush.FeatureType.LINEAR, 0.0, 0.8),
		"road": _brush(TerrainBrush.FeatureType.LINEAR, 0.5, 1.0, 2, 60.0, 0.5),
	}


func _brush(
	type: TerrainBrush.FeatureType,
	move: float,
	riverine: float,
	z: int = 0,
	bridge_tons: float = 0.0,
	road_bias: float = 1.0
) -> TerrainBrush:
	var b := TerrainBrush.new()
	b.feature_type = type
	b.mv_foot = move
	b.mv_tracked = move
	b.mv_wheeled = move
	b.mv_riverine = riverine
	b.z_index = z
	b.bridge_capacity_tons = bridge_tons
	b.road_bias = road_bias
	return b


func _map(with_bridge: bool = true) -> TerrainData:
	var t := TerrainData.new()
	t.width_m = 1000
	t.height_m = 1000
	t.fit_elevation()
	t.surfaces.append(
		_surface(
			"water", [Vector2(400, 0), Vector2(600, 0), Vector2(600, 1000), Vector2(400, 1000)]
		)
	)
	if with_bridge:
		t.lines.append(_line("bridge", [Vector2(350, 500), Vector2(650, 500)]))
	return t


func _surface(brush: String, pts: Array[Vector2]) -> TerrainSurface:
	var s := TerrainSurface.new()
	s.brush_id = brush
	s.points = PackedVector2Array(pts)
	return s


func _line(brush: String, pts: Array[Vector2]) -> TerrainLine:
	var l := TerrainLine.new()
	l.brush_id = brush
	l.points = PackedVector2Array(pts)
	return l


func test_elevation_adds_base_to_nearest_sample() -> void:
	var t := _map()
	t.base_elevation_m = 300
	t.elevation.set_pixel(5, 5, Color(12.0, 0, 0))
	var model := TerrainModel.new(t, _brushes)
	assert_float(model.elevation_m_at(Vector2(100, 100))).is_equal(312.0)
	assert_float(model.elevation_m_at(Vector2(-50, -50))).is_equal(300.0)


func test_top_area_wins() -> void:
	var t := _map()
	var square: Array[Vector2] = [
		Vector2(0, 0), Vector2(200, 0), Vector2(200, 200), Vector2(0, 200)
	]
	t.surfaces.append(_surface("woods", square))
	t.surfaces.append(_surface("field", square))
	var model := TerrainModel.new(t, _brushes)
	assert_object(model.area_brush_at(Vector2(100, 100))).is_same(_brushes["woods"])
	assert_object(model.area_brush_at(Vector2(500, 100))).is_same(_brushes["water"])
	assert_object(model.area_brush_at(Vector2(800, 100))).is_null()


func test_foot_path_uses_the_bridge() -> void:
	var nav := Navigation.new(TerrainModel.new(_map(), _brushes))
	var path := nav.find_path_m(Mobility.Profile.FOOT, Vector2(100, 100), Vector2(900, 100))
	assert_int(path.size()).is_greater(0)
	var crossing := path[path.size() / 2]
	assert_float(crossing.y).is_between(500.0 - PathGrid.LINE_RADIUS_M - PathGrid.CELL_M, 525.0)


func test_river_without_bridge_blocks_foot_but_not_boats() -> void:
	var nav := Navigation.new(TerrainModel.new(_map(false), _brushes))
	(
		assert_array(nav.find_path_m(Mobility.Profile.FOOT, Vector2(100, 100), Vector2(900, 100)))
		. is_empty()
	)
	var boat := nav.find_path_m(Mobility.Profile.RIVERINE, Vector2(100, 100), Vector2(900, 100))
	assert_int(boat.size()).is_greater(0)


func test_creek_blocks_unless_a_road_crosses() -> void:
	var t := _map()
	t.lines.append(_line("creek", [Vector2(200, 0), Vector2(200, 1000)]))
	var model := TerrainModel.new(t, _brushes)
	var nav := Navigation.new(model)
	(
		assert_array(nav.find_path_m(Mobility.Profile.FOOT, Vector2(50, 100), Vector2(300, 100)))
		. is_empty()
	)
	t.lines.append(_line("road", [Vector2(0, 800), Vector2(390, 800)]))
	nav.invalidate()
	(
		assert_int(
			nav.find_path_m(Mobility.Profile.FOOT, Vector2(50, 100), Vector2(300, 100)).size()
		)
		. is_greater(0)
	)


func test_cliff_blocks_and_slope_costs() -> void:
	var t := _map()
	for y in t.elevation.get_height():
		t.elevation.set_pixel(10, y, Color(40.0, 0, 0))  # x = 200 m, 40 m high wall
	var grid := PathGrid.new(TerrainModel.new(t, _brushes), Mobility.Profile.FOOT)
	assert_bool(grid.is_blocked(Vector2(200, 300))).is_true()
	assert_float(grid.cost_at(Vector2(800, 300))).is_equal(1.0)


func test_roads_are_preferred_only_on_road_routes() -> void:
	var t := _map()
	t.lines.append(_line("road", [Vector2(650, 100), Vector2(950, 100)]))
	var model := TerrainModel.new(t, _brushes)
	var on_road := Vector2(800, 100)
	var roads := PathGrid.new(model, Mobility.Profile.WHEELED, PathGrid.Route.ROADS)
	var shortest := PathGrid.new(model, Mobility.Profile.WHEELED, PathGrid.Route.SHORTEST)
	assert_float(roads.cost_at(on_road)).is_equal(0.25)
	assert_float(shortest.cost_at(on_road)).is_equal(0.5)


func test_travel_time_scales_with_cost() -> void:
	var grid := PathGrid.new(TerrainModel.new(_map(), _brushes), Mobility.Profile.FOOT)
	var path := PackedVector2Array([Vector2(712.5, 112.5), Vector2(812.5, 112.5)])
	assert_float(grid.travel_time_s(path, 2.0)).is_equal(50.0)
	var wet := PackedVector2Array([Vector2(450, 112.5), Vector2(550, 112.5)])
	assert_float(grid.travel_time_s(wet, 2.0)).is_equal(INF)


func test_real_maps_build() -> void:
	var content: ContentService = auto_free(ContentService.new())
	var brushes := content.all_brushes()
	for t in content.all_terrains():
		var model := TerrainModel.new(t, brushes)
		assert_array(model.missing_brushes).is_empty()
		var start := Time.get_ticks_msec()
		var grid := Navigation.new(model).grid(Mobility.Profile.TRACKED)
		var ms := Time.get_ticks_msec() - start
		assert_int(grid.cols * grid.rows).is_greater(0)
		assert_int(ms).override_failure_message("%s took %d ms" % [t.id, ms]).is_less(2000)


func test_blocked_start_or_goal_moves_to_nearest_bank() -> void:
	var t := _map()
	t.lines.append(_line("creek", [Vector2(200, 0), Vector2(200, 1000)]))
	var nav := Navigation.new(TerrainModel.new(t, _brushes))
	# 5 m east of the creek: that cell is blocked, the next one east is not.
	var to_bank := nav.find_path_m(Mobility.Profile.FOOT, Vector2(350, 100), Vector2(205, 100))
	assert_int(to_bank.size()).is_greater(0)
	assert_float(to_bank[to_bank.size() - 1].x).is_greater(200.0)
	var from_bank := nav.find_path_m(Mobility.Profile.FOOT, Vector2(205, 100), Vector2(350, 100))
	assert_int(from_bank.size()).is_greater(0)


func test_straight_leg_across_water_is_blocked() -> void:
	var grid := PathGrid.new(TerrainModel.new(_map(false), _brushes), Mobility.Profile.FOOT)
	# The midpoint (645 m) is dry; only sampling along the leg sees the river at 400-600 m.
	var leg := PackedVector2Array([Vector2(300, 112.5), Vector2(990, 112.5)])
	assert_float(grid.travel_time_s(leg, 2.0)).is_equal(INF)
	var dry := PackedVector2Array([Vector2(612.5, 112.5), Vector2(912.5, 112.5)])
	assert_float(grid.travel_time_s(dry, 2.0)).is_equal(150.0)


func test_cover_route_keeps_to_concealing_ground() -> void:
	var t := _map()
	var cover := _brush(TerrainBrush.FeatureType.AREA, 1.5, 1.0, 1)
	cover.concealment = 0.5
	_brushes["cover"] = cover
	# A wood south of the straight line between two points on the west bank.
	t.surfaces.append(
		_surface("cover", [Vector2(0, 600), Vector2(350, 600), Vector2(350, 800), Vector2(0, 800)])
	)
	var model := TerrainModel.new(t, _brushes)
	var from := Vector2(50, 550)
	var to := Vector2(300, 550)
	var direct := PathGrid.new(model, Mobility.Profile.FOOT, PathGrid.Route.SHORTEST)
	var hidden := PathGrid.new(model, Mobility.Profile.FOOT, PathGrid.Route.COVER)
	var in_woods := func(path: PackedVector2Array) -> int:
		return Array(path).filter(func(p: Vector2) -> bool: return p.y > 600.0).size()
	assert_int(in_woods.call(direct.find_path_m(from, to))).is_equal(0)
	assert_int(in_woods.call(hidden.find_path_m(from, to))).is_greater(5)
	# Speed costs are untouched: the open-ground penalty only steers the route.
	assert_float(direct.cost_at(Vector2(100, 300))).is_equal(1.0)


func test_lines_near_matches_checking_every_line() -> void:
	var data := Content.fresh("terrains", "fulda_gap") as TerrainData
	var model := TerrainModel.new(data, Content.all_brushes())
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 300:
		var p := Vector2(rng.randf() * data.width_m, rng.randf() * data.height_m)
		var r := rng.randf_range(1.0, 60.0)
		var expected: Array[TerrainModel.Line] = []
		for line in model.lines():
			if TerrainModel.distance_to_polyline(p, line.line.points) <= r:
				expected.append(line)
		assert_array(model.lines_near(p, r)).is_equal(expected)


func test_survey_matches_looking_up_each_cell() -> void:
	var data := Content.fresh("terrains", "fulda_gap") as TerrainData
	var model := TerrainModel.new(data, Content.all_brushes())
	var s := TerrainSurvey.new(model, PathGrid.CELL_M, PathGrid.LINE_RADIUS_M)
	var lines := model.lines()
	var areas := model.areas()
	var wrong := 0
	for y in s.rows:
		for x in s.cols:
			var c := y * s.cols + x
			var p := s.centre(x, y)
			var a := s.area[c]
			if (areas[a].brush if a >= 0 else null) != model.area_brush_at(p):
				wrong += 1
			var expected := PackedInt32Array()
			for line in model.lines_near(p, PathGrid.LINE_RADIUS_M):
				expected.append(lines.find(line))
			if (s.lines.get(c, PackedInt32Array()) as PackedInt32Array) != expected:
				wrong += 1
			var h := PathGrid.CELL_M * 0.5
			var dx := (
				model.elevation_m_at(p + Vector2(h, 0)) - model.elevation_m_at(p - Vector2(h, 0))
			)
			var dy := (
				model.elevation_m_at(p + Vector2(0, h)) - model.elevation_m_at(p - Vector2(0, h))
			)
			if absf(s.grade[c] - Vector2(dx, dy).length() / PathGrid.CELL_M) > 1e-4:
				wrong += 1
	assert_int(wrong).is_equal(0)


func test_water_crossings_match_sampling_every_road() -> void:
	for id: String in ["fulda_gap", "rhine_bridge", "wildflecken_sinn_valley"]:
		var model := TerrainModel.new(
			Content.fresh("terrains", id) as TerrainData, Content.all_brushes()
		)
		for line in model.lines():
			var pts := line.line.points
			assert_array(model.water_crossings(pts)).is_equal(_sampled_crossings(model, pts))


# Crossings found by testing for water every WATER_STEP_M along the whole line.
func _sampled_crossings(model: TerrainModel, points: PackedVector2Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var along := 0.0
	var start := -1.0
	var pad := TerrainModel.CROSSING_PAD_M
	for i in range(1, points.size()):
		var a := points[i - 1]
		var seg := a.distance_to(points[i])
		var t := 0.0
		while t <= seg:
			var wet := model.is_water(a.lerp(points[i], t / seg if seg > 0.0 else 0.0))
			if wet and start < 0.0:
				start = along + t
			elif not wet and start >= 0.0:
				out.append(Vector2(start - pad, along + t + pad))
				start = -1.0
			t += TerrainModel.WATER_STEP_M
		along += seg
	if start >= 0.0:
		out.append(Vector2(start - pad, along))
	for i in out.size():
		out[i] = out[i].clamp(Vector2.ZERO, Vector2.ONE * along)
	return out


func test_a_bridge_changed_in_one_place_is_patched_as_if_built_anew() -> void:
	var t := _map()
	t.lines.append(_line("creek", [Vector2(200, 0), Vector2(200, 1000)]))
	var road := _line("road", [Vector2(0, 800), Vector2(390, 800)])
	t.lines.append(road)
	var model := TerrainModel.new(t, _brushes)
	var nav := Navigation.new(model)
	var patched := nav.grid(Mobility.Profile.FOOT)
	t.lines.erase(road)
	nav.invalidate(Rect2(Vector2(0, 760), Vector2(390, 80)))
	var fresh := Navigation.new(TerrainModel.new(t, _brushes)).grid(Mobility.Profile.FOOT)
	assert_object(nav.grid(Mobility.Profile.FOOT)).is_same(patched)  # kept, not rebuilt
	for y in patched.rows:
		for x in patched.cols:
			var p := patched.cell_center_m(Vector2i(x, y))
			assert_bool(patched.is_blocked(p)).is_equal(fresh.is_blocked(p))
			assert_float(patched.cost_at(p)).is_equal_approx(fresh.cost_at(p), 1e-4)
	(
		assert_array(nav.find_path_m(Mobility.Profile.FOOT, Vector2(50, 100), Vector2(300, 100)))
		. is_empty()
	)

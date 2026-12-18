extends GdUnitTestSuite

var _map: TerrainMap
var _terrain: TerrainData


func before_test() -> void:
	_terrain = TerrainData.new()
	_terrain.width_m = 3000
	_terrain.height_m = 2000
	_terrain.fit_elevation()
	var scene: PackedScene = load("res://ui/map/terrain_map.tscn")
	_map = auto_free(scene.instantiate())
	add_child(_map)
	_map.show_terrain(TerrainModel.new(_terrain, {} as Dictionary[String, TerrainBrush]))


func test_map_is_terrain_plus_margins() -> void:
	# Margins scale with the shorter side: 5 % sides, 5.5 % top; under the map 5 % for its
	# numbers, the 40 % band (legend, scales, guides) and 2.5 % of paper.
	assert_vector(_map.terrain_origin).is_equal(Vector2(100, 110))
	assert_vector(_map.size).is_equal(Vector2(3200, 3060))


func test_coordinate_round_trip() -> void:
	var p := Vector2(1234, 567)
	assert_vector(_map.map_to_terrain(_map.terrain_to_map(p))).is_equal(p)
	assert_bool(_map.is_inside_terrain(_map.terrain_to_map(p))).is_true()
	assert_bool(_map.is_inside_terrain(Vector2(10, 10))).is_false()
	assert_bool(_map.is_inside_map(Vector2(10, 10))).is_true()
	assert_vector(_map.clamp_to_terrain(Vector2(-5, 2500))).is_equal(Vector2(0, 2000))


func test_cleared_map_reports_nothing_inside() -> void:
	_map.show_terrain(null)
	assert_bool(_map.is_inside_terrain(Vector2(500, 500))).is_false()


func test_union_merges_overlaps_and_keeps_holes() -> void:
	var sq := func(x: float, y: float, w: float, h: float) -> PackedVector2Array:
		return PackedVector2Array(
			[Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]
		)
	var polys: Array[PackedVector2Array] = [
		sq.call(0, 0, 30, 10),
		sq.call(0, 0, 10, 30),
		sq.call(20, 0, 10, 30),
		sq.call(0, 20, 30, 10),
		sq.call(100, 100, 5, 5),
	]
	var parts := SurfaceLayer.union(polys)
	assert_int(parts[0].size()).is_equal(2)  # the ring and the separate square
	assert_int(parts[1].size()).is_equal(1)  # the ring's hole


func test_a_dry_area_over_a_crossing_takes_its_bridge_away() -> void:
	var model := TerrainModel.new(_terrain, Content.all_brushes())
	_map.show_terrain(model)
	var river := TerrainSurface.new()
	river.brush_id = "water"
	river.points = _rect(1000, 0, 400, 2000)
	_terrain.surfaces.append(river)
	var road := TerrainLine.new()
	road.brush_id = "primary_road"
	road.points = PackedVector2Array([Vector2(0, 1000), Vector2(3000, 1000)])
	_terrain.lines.append(road)
	model.refresh()
	_map.refresh()
	var lines := _map.get_node("Terrain/Lines")
	assert_int((lines.get("_bridges") as Array).size()).is_equal(1)
	var town := TerrainSurface.new()  # drawn over the water where the road crosses it
	town.id = 1
	town.brush_id = "populated_area"
	town.points = _rect(900, 800, 600, 400)
	_terrain.surfaces.append(town)
	model.refresh()
	_map.refresh()
	assert_int((lines.get("_bridges") as Array).size()).is_equal(0)


func _rect(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array(
		[Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]
	)


func test_a_stream_runs_under_a_lake() -> void:
	var model := TerrainModel.new(_terrain, Content.all_brushes())
	_map.show_terrain(model)
	var lake := TerrainSurface.new()
	lake.brush_id = "water"
	lake.points = _rect(1000, 500, 1000, 1000)
	_terrain.surfaces.append(lake)
	var stream := TerrainLine.new()
	stream.brush_id = "perennial_stream"
	stream.points = PackedVector2Array([Vector2(0, 1000), Vector2(3000, 1000)])
	_terrain.lines.append(stream)
	model.refresh()
	_map.refresh()
	var drawn: Array = _map.get_node("Terrain/Lines").get("_lines")
	var spans: Array[float] = []
	for l: TerrainModel.Line in drawn:
		spans.append(l.line.points[0].x)
		spans.append(l.line.points[-1].x)
	spans.sort()
	assert_array(spans).is_equal([0.0, 1000.0, 2000.0, 3000.0])

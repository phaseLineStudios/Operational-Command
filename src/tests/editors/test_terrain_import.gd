extends GdUnitTestSuite

var _area := TerrainImport.new(Vector2(10.0, 50.0), Vector2i(2000, 2000))


func test_utm_matches_known_grid_references() -> void:
	# the Washington Monument: MGRS 18S UJ 23487 06483
	var monument := TerrainImport.utm(Vector2(-77.0352, 38.8895))
	assert_str(monument["zone"]).is_equal("18S")
	assert_str(monument["square"]).is_equal("UJ")
	assert_float(monument["easting"]).is_equal_approx(323487.0, 5.0)
	assert_float(monument["northing"]).is_equal_approx(4306483.0, 5.0)
	var fulda := TerrainImport.utm(Vector2(9.70, 50.55))
	assert_str(fulda["zone"] + fulda["square"]).is_equal("32UNB")


func test_tile_positions_round_trip() -> void:
	assert_vector(TerrainImport.tile_at(Vector2.ZERO, 1)).is_equal_approx(
		Vector2.ONE, Vector2.ONE * 1e-5
	)
	var geo := Vector2(9.7, 50.55)
	var back := TerrainImport.geo_at(TerrainImport.tile_at(geo, 13), 13)
	assert_vector(back).is_equal_approx(geo, Vector2.ONE * 1e-4)
	assert_vector(_area.to_map(_area.to_geo(Vector2(1234, 567)))).is_equal_approx(
		Vector2(1234, 567), Vector2.ONE * 0.5
	)


func test_heights_come_from_the_tiles() -> void:
	var tile := Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	tile.fill(Color8(129, 244, 0))  # 129 * 256 + 244 - 32768 = 500 m
	var tiles: Dictionary[Vector2i, Image] = {}
	for key in _area.height_tiles():
		tiles[key] = tile
	var data := _area.build("Test", tiles, {})
	assert_vector(Vector2(data.elevation.get_size())).is_equal(Vector2(data.elevation_size()))
	assert_float(data.elevation.get_pixel(50, 50).r).is_equal_approx(500.0, 0.01)
	assert_int(data.contour_interval_m).is_equal(10)
	assert_str(data.grid_zone).is_equal("32U")


func test_osm_features_become_clipped_terrain_features() -> void:
	var data := TerrainData.new()
	var osm := {
		"elements":
		[
			_way(
				{"highway": "primary"},
				[Vector2(-500, 1000), Vector2(1000, 1000), Vector2(1000, 1500)]
			),
			_way({"highway": "footway"}, [Vector2(100, 100), Vector2(200, 200)]),
			_way({"waterway": "stream"}, [Vector2(3000, 3000), Vector2(4000, 3000)]),
			{
				"type": "relation",
				"tags": {"type": "multipolygon", "landuse": "industrial"},
				"members":
				[
					_member([Vector2(200, 200), Vector2(600, 200), Vector2(600, 600)]),
					_member([Vector2(200, 200), Vector2(200, 600), Vector2(600, 600)]),
				],
			},
			_node({"place": "village", "name": "Testdorf"}, Vector2(1000, 300)),
			_node({"amenity": "school"}, Vector2(100, 100)),
		]
	}
	OsmFeatures.add_to(data, osm, _area)
	assert_int(data.lines.size()).is_equal(1)
	var road := data.lines[0]
	assert_str(road.brush_id).is_equal("primary_road")
	assert_float(road.width_px).is_equal(10.0)
	assert_float(road.points[0].x).is_equal_approx(0.0, 0.5)
	assert_int(data.surfaces.size()).is_equal(1)
	assert_str(data.surfaces[0].brush_id).is_equal("populated_area")
	assert_float(_polygon_area(data.surfaces[0].points)).is_equal_approx(160000.0, 200.0)
	assert_int(data.labels.size()).is_equal(1)
	assert_str(data.labels[0].text).is_equal("Testdorf")
	assert_int(data.labels[0].size).is_equal(OsmFeatures.PLACES["village"])
	assert_int(data.points.size()).is_equal(1)
	assert_str(data.points[0].brush_id).is_equal("school")


func test_buildings_become_rectangles_around_their_outlines() -> void:
	var data := TerrainData.new()
	var osm := {
		"elements":
		[
			_way({"building": "house"}, _box(Vector2(200, 200), Vector2(20, 10))),
			_way({"building": "barn"}, _box(Vector2(1500, 1500), Vector2(10, 30))),
			_way({"building": "shed"}, _box(Vector2(2500, 500), Vector2(10, 10))),
			_way({"building": "hall"}, _turned(_box(Vector2(-15, -5), Vector2(30, 10)), 30.0)),
			_node({"natural": "peak", "name": "Wasserkuppe"}, Vector2(1200, 400)),
			_node({"place": "hamlet", "name": "Weiler"}, Vector2(800, 900)),
			_node({"power": "substation", "substation": "distribution"}, Vector2(900, 900)),
			_node({"power": "substation", "voltage": "110000;20000"}, Vector2(950, 950)),
		]
	}
	OsmFeatures.add_to(data, osm, _area)
	# the shed is off the sheet; the village transformer is left out
	assert_int(data.points.size()).is_equal(4)
	assert_str(data.points[3].brush_id).is_equal("substation")
	var house := data.points[0]
	assert_str(house.brush_id).is_equal("building")
	assert_vector(house.pos).is_equal_approx(Vector2(210, 205), Vector2.ONE)
	assert_float(minf(house.size_m.x, house.size_m.y)).is_equal_approx(10.0, 0.1)
	assert_float(maxf(house.size_m.x, house.size_m.y)).is_equal_approx(20.0, 0.1)
	var barn := data.points[1]
	assert_vector(barn.pos).is_equal_approx(Vector2(1505, 1515), Vector2.ONE)
	assert_float(barn.size_m.x * barn.size_m.y).is_equal_approx(300.0, 0.5)
	var hall := data.points[2]
	assert_vector(hall.pos).is_equal_approx(Vector2(1000, 1000), Vector2.ONE)
	assert_float(hall.size_m.x * hall.size_m.y).is_equal_approx(300.0, 0.5)
	assert_float(fposmod(hall.rot, 90.0)).is_equal_approx(30.0, 0.5)
	var names := data.labels.map(func(l: TerrainLabel) -> String: return "%s %d" % [l.text, l.size])
	assert_array(names).contains_exactly_in_any_order(["Wasserkuppe 30", "Weiler 38"])


func test_holes_are_cut_out_of_areas() -> void:
	var square: Array[PackedVector2Array] = [
		PackedVector2Array(_box(Vector2.ZERO, Vector2(100, 100)))
	]
	var hole: Array[PackedVector2Array] = [
		PackedVector2Array(_box(Vector2(40, 40), Vector2(20, 20)))
	]
	var pieces := SurfaceLayer.cut_holes(square, hole)
	var area := 0.0
	var covers_middle := false
	var covers_corner := false
	for piece in pieces:
		var signed := 0.0
		for i in piece.size():
			signed += piece[i].cross(piece[(i + 1) % piece.size()]) * 0.5
		area += absf(signed)
		covers_middle = covers_middle or Geometry2D.is_point_in_polygon(Vector2(50, 50), piece)
		covers_corner = covers_corner or Geometry2D.is_point_in_polygon(Vector2(10, 10), piece)
	assert_float(area).is_equal_approx(9600.0, 1.0)
	assert_bool(covers_middle).is_false()
	assert_bool(covers_corner).is_true()


func test_simplify_drops_points_on_a_straight_run() -> void:
	var line := PackedVector2Array(
		[Vector2(0, 0), Vector2(50, 0.5), Vector2(100, 0), Vector2(100, 80)]
	)
	assert_array(Array(OsmFeatures.simplify(line, 2.0))).is_equal(
		[Vector2(0, 0), Vector2(100, 0), Vector2(100, 80)]
	)


func test_query_asks_for_the_tables_in_the_box() -> void:
	var q := OsmFeatures.query(Vector2(9.5, 50.4), Vector2(9.8, 50.6))
	assert_str(q).contains('way["highway"~"^(motorway|trunk|')
	assert_str(q).contains("(50.400002,9.500000,50.599998,9.800000)")  # south, west, north, east
	assert_str(q).ends_with("out geom;")


# Full-precision degrees, as OSM sends them.
func _geo(map_m: Vector2) -> Dictionary:
	var lon: float = _area.corner.x + map_m.x / _area.per_deg.x
	var lat: float = _area.corner.y - map_m.y / _area.per_deg.y
	return {"lat": lat, "lon": lon}


func _way(tags: Dictionary, points: Array[Vector2]) -> Dictionary:
	return {"type": "way", "tags": tags, "geometry": points.map(_geo)}


# [param points] turned [param deg] degrees about the origin, then moved to (1000, 1000).
func _turned(points: Array[Vector2], deg: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in points:
		out.append(p.rotated(deg_to_rad(deg)) + Vector2(1000, 1000))
	return out


# A closed rectangle from [param corner], [param size] metres.
func _box(corner: Vector2, size: Vector2) -> Array[Vector2]:
	return [corner, corner + Vector2(size.x, 0), corner + size, corner + Vector2(0, size.y), corner]


func _member(points: Array[Vector2]) -> Dictionary:
	return {"type": "way", "role": "outer", "geometry": points.map(_geo)}


func _node(tags: Dictionary, at: Vector2) -> Dictionary:
	var e := _geo(at)
	e["type"] = "node"
	e["tags"] = tags
	return e


static func _polygon_area(points: PackedVector2Array) -> float:
	var sum := 0.0
	for i in points.size():
		sum += points[i].cross(points[(i + 1) % points.size()])
	return absf(sum) * 0.5


func test_rivers_are_too_deep_to_wade() -> void:
	var data := TerrainData.new()
	var osm := {"elements": [_way({"waterway": "river"}, [Vector2(100, 500), Vector2(900, 500)])]}
	OsmFeatures.add_to(data, osm, _area)
	assert_str(data.lines[0].brush_id).is_equal("river")
	var river := Content.brush("river")
	for p: Mobility.Profile in [Mobility.Profile.TRACKED, Mobility.Profile.FOOT]:
		assert_float(river.movement_multiplier(p)).is_equal(0.0)

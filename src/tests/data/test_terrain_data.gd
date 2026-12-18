extends GdUnitTestSuite

const DIR := "res://data/terrains"
const BRUSH_DIR := "res://assets/terrain_brushes"


func _load(file: String, dir := DIR) -> TerrainData:
	var result := DataFile.read("%s/%s" % [dir, file], TerrainData.migrator())
	assert_str(result.error).is_empty()
	var terrain := TerrainData.from_dict(result.reader)
	assert_array(result.reader.issues).is_empty()
	return terrain


func _files() -> Array:
	return Array(DirAccess.get_files_at(DIR)).filter(
		func(f: String) -> bool: return f.ends_with(".json")
	)


func test_every_terrain_loads_and_round_trips() -> void:
	assert_int(_files().size()).is_greater(0)
	for file: String in _files():
		var t := _load(file)
		assert_str(t.id).is_not_empty()
		assert_vector(Vector2(t.elevation.get_size())).is_equal(Vector2(t.elevation_size()))
		var again := TerrainData.from_dict(DictReader.new(t.to_dict()))
		assert_dict(again.to_dict()).is_equal(t.to_dict())


func test_raw_elevation_keeps_every_sample() -> void:
	var raw := JsonFile.read(DIR + "/rhine_bridge.json")
	var old: Dictionary = raw.data["elevation"]["raw"]
	var b64: String = old["data"]
	var bytes := Marshalls.base64_to_raw(b64)
	var t := _load("rhine_bridge.json")
	assert_int(t.elevation.get_width()).is_equal(100)
	for i: int in [0, 1, 777, 9999]:
		var px := t.elevation.get_pixel(i % 100, i / 100).r
		assert_float(px).is_equal_approx(bytes.decode_float(i * 4), 0.0001)


func test_png_elevation_is_converted() -> void:
	var t := _load("fulda_gap.json")
	assert_vector(Vector2(t.elevation.get_size())).is_equal(Vector2(100, 100))
	var encoded: Dictionary = t.to_dict()["elevation"]
	assert_str(encoded["data"]).is_not_empty()
	assert_int(t.base_elevation_m).is_equal(326)


func test_features_refer_to_existing_brushes() -> void:
	for file: String in _files():
		var t := _load(file)
		var features: Array = t.surfaces + t.lines + t.points
		assert_int(features.size()).is_greater(0)
		for f: Resource in features:
			var brush_id: String = f.get("brush_id")
			var path := "%s/%s.tres" % [BRUSH_DIR, brush_id]
			assert_bool(ResourceLoader.exists(path)).override_failure_message(path).is_true()


func test_every_brush_loads_with_its_values() -> void:
	for file in DirAccess.get_files_at(BRUSH_DIR):
		if file.ends_with(".tres"):
			var brush := load("%s/%s" % [BRUSH_DIR, file]) as TerrainBrush
			assert_object(brush).override_failure_message(file).is_not_null()
			assert_str(brush.legend_title).is_not_empty()
	var woodland: TerrainBrush = load(BRUSH_DIR + "/woodland.tres")
	assert_float(woodland.movement_multiplier(Mobility.Profile.FOOT)).is_equal(1.2)
	assert_float(woodland.concealment).is_equal(0.5)
	var building: TerrainBrush = load(BRUSH_DIR + "/building.tres")
	assert_object(building.symbol).is_not_null()


func test_point_rotation_is_kept() -> void:
	var t := _load("wildflecken_training_area.json", "res://tests/data/legacy")
	var rotated := t.points.filter(func(p: TerrainPoint) -> bool: return p.rot != 0.0)
	assert_int(rotated.size()).is_greater(0)


func test_broken_elevation_is_reported() -> void:
	var reader := DictReader.new(
		{"id": "t", "elevation": {"width": 10, "height": 10, "data": "AAAA"}}
	)
	var t := TerrainData.from_dict(reader)
	assert_array(reader.issues).has_size(1)
	assert_vector(Vector2(t.elevation.get_size())).is_equal(Vector2(100, 100))


func test_broken_legacy_png_is_reported() -> void:
	var migrated := TerrainData.migrator().migrate({"elevation": {"png_b64": "bm90IGEgcG5n"}})
	var reader := DictReader.new(migrated.data)
	TerrainData.from_dict(reader)
	assert_array(reader.issues).has_size(1)


func test_sheet_data_has_defaults_and_is_kept() -> void:
	var old := TerrainData.from_dict(DictReader.new({"id": "x", "metadata": {"sheet": "5524"}}))
	assert_str(old.series).is_equal("M745")
	assert_str(old.grid_zone).is_equal("32U")
	assert_str(old.sheet).is_equal("5524")
	old.latitude = 50.4321
	old.gm_angle_mils = 12
	old.grid_square = "NA"
	var again := TerrainData.from_dict(DictReader.new(old.to_dict()))
	assert_float(again.latitude).is_equal_approx(50.4321, 0.00001)
	assert_int(again.gm_angle_mils).is_equal(12)
	assert_str(again.grid_square).is_equal("NA")

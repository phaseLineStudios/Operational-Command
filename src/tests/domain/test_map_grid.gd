extends GdUnitTestSuite

var _terrain: TerrainData


func before_test() -> void:
	_terrain = TerrainData.new()
	_terrain.grid_start_x = 100
	_terrain.grid_start_y = 200


func test_reference_digits() -> void:
	var p := Vector2(1234.5, 567.8)
	assert_str(MapGrid.to_reference(p, _terrain)).is_equal("112205")
	assert_str(MapGrid.to_reference(p, _terrain, 8)).is_equal("11232056")
	assert_str(MapGrid.to_reference(p, _terrain, 10)).is_equal("1123420567")
	assert_str(MapGrid.to_reference(p, _terrain, 7)).is_equal("112205")


func test_position_from_reference() -> void:
	assert_vector(MapGrid.to_position("112 205", _terrain)).is_equal(Vector2(1250, 550))
	assert_vector(MapGrid.to_position("1123-2056", _terrain)).is_equal(Vector2(1230, 560))
	assert_vector(MapGrid.to_position("1123420567", _terrain)).is_equal(Vector2(1234, 567))


func test_round_trip_lands_in_same_square() -> void:
	for p: Vector2 in [Vector2(0, 0), Vector2(99.9, 1999), Vector2(2950, 10)]:
		var back := MapGrid.to_position(MapGrid.to_reference(p, _terrain, 10), _terrain)
		assert_vector(back).is_equal(p.floor())


func test_bad_reference_is_inf() -> void:
	assert_bool(MapGrid.to_position("12345", _terrain).is_finite()).is_false()
	assert_bool(MapGrid.to_position("", _terrain).is_finite()).is_false()


func test_numbers_run_from_999_into_000_and_back() -> void:
	_terrain.grid_start_x = 995
	var p := Vector2(712, 40)  # square 7 from 995: 002
	assert_str(MapGrid.to_reference(p, _terrain)).is_equal("002200")
	assert_vector(MapGrid.to_position("002200", _terrain)).is_equal(Vector2(750, 50))
	assert_str(MapGrid.to_reference(Vector2(450, 40), _terrain)).is_equal("999200")


func test_a_zone_and_square_prefix_is_read_past() -> void:
	var at := MapGrid.to_position("112205", _terrain)
	assert_vector(MapGrid.to_position("NB112205", _terrain)).is_equal(at)
	assert_vector(MapGrid.to_position("32UNB 112 205", _terrain)).is_equal(at)
	assert_vector(MapGrid.to_position("32u nb112205", _terrain)).is_equal(at)

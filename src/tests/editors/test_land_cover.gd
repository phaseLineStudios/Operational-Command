extends GdUnitTestSuite
## Reading WorldCover's tile tables and tracing its classes into terrain areas.


func test_file_names_count_from_the_south_west_corner() -> void:
	assert_str(LandCover.file_name(48, 9)).is_equal("N48E009")
	assert_str(LandCover.file_name(-3, -75)).is_equal("S03W075")


func test_tile_table_is_read_from_the_tiff_header() -> void:
	var table := LandCover.tiff_tiles(_tiff(1))
	assert_int(table["width"]).is_equal(36000)
	assert_int(table["tile"]).is_equal(1024)
	var offsets: PackedInt64Array = table["offsets"]
	var counts: PackedInt64Array = table["counts"]
	assert_array(Array(offsets)).is_equal([1000, 2000, 3000, 4000])
	assert_array(Array(counts)).is_equal([10, 20, 30, 40])
	assert_dict(LandCover.tiff_tiles(_tiff(2))).is_empty()  # a predictor it cannot undo
	assert_dict(LandCover.tiff_tiles(PackedByteArray([1, 2, 3]))).is_empty()


func test_classes_become_areas_without_specks_and_with_clearings() -> void:
	var cells := PackedByteArray()
	cells.resize(60 * 60)
	cells.fill(30)  # grassland
	for y in range(10, 50):
		for x in range(10, 50):
			if not (x >= 25 and x < 35 and y >= 25 and y < 35):  # a 200 m clearing
				cells[y * 60 + x] = 10  # trees
	cells[5 * 60 + 5] = 20  # one shrub cell: a speck
	for y in range(54, 57):
		for x in range(54, 57):
			cells[y * 60 + x] = 10  # a copse under a hectare
	var classes := Image.create_from_data(60, 60, false, Image.FORMAT_L8, cells)
	var out := LandCover.surfaces(classes, Vector2(1200, 1200))  # 20 m cells
	assert_array(out.keys()).contains_exactly(["woodland"])
	var area := 0.0
	var in_clearing := false
	var in_wood := false
	for piece: PackedVector2Array in out["woodland"]:
		var signed := 0.0
		for i in piece.size():
			signed += piece[i].cross(piece[(i + 1) % piece.size()]) * 0.5
		area += absf(signed)
		in_clearing = in_clearing or Geometry2D.is_point_in_polygon(Vector2(600, 600), piece)
		in_wood = in_wood or Geometry2D.is_point_in_polygon(Vector2(300, 300), piece)
	# tracing cell edges trims the corners a little
	assert_float(area).is_equal_approx(600000.0, 30000.0)
	assert_bool(in_clearing).is_false()
	assert_bool(in_wood).is_true()


# A little-endian TIFF header with a 2 x 2 tile table, deflate, and [param predictor].
func _tiff(predictor: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(400)
	b.encode_u32(0, 0x002A4949)  # "II", 42
	b.encode_u32(4, 8)
	var entries: Array[PackedInt32Array] = [
		PackedInt32Array([256, 3, 1, 36000]),
		PackedInt32Array([259, 3, 1, 8]),
		PackedInt32Array([317, 3, 1, predictor]),
		PackedInt32Array([322, 3, 1, 1024]),
		PackedInt32Array([323, 3, 1, 1024]),
		PackedInt32Array([324, 4, 4, 200]),
		PackedInt32Array([325, 4, 4, 300]),
	]
	b.encode_u16(8, entries.size())
	for i in entries.size():
		var e := entries[i]
		var at := 10 + 12 * i
		b.encode_u16(at, e[0])
		b.encode_u16(at + 2, e[1])
		b.encode_u32(at + 4, e[2])
		b.encode_u32(at + 8, e[3])
	for i in 4:
		b.encode_u32(200 + i * 4, (i + 1) * 1000)
		b.encode_u32(300 + i * 4, (i + 1) * 10)
	return b


func test_cover_reaching_the_sheet_edge_touches_it() -> void:
	var cells := PackedByteArray()
	cells.resize(60 * 60)
	cells.fill(10)  # trees everywhere
	var classes := Image.create_from_data(60, 60, false, Image.FORMAT_L8, cells)
	var out := LandCover.surfaces(classes, Vector2(1200, 1200))
	var ring: PackedVector2Array = out["woodland"][0]
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	assert_that(box).is_equal(Rect2(0, 0, 1200, 1200))

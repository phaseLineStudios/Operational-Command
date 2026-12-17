extends GdUnitTestSuite


func test_roamers_take_the_longest_round_length_that_fits() -> void:
	# a sheet at 1:6,100: 200 m is 3.3 cm, 250 m would be 4.1 cm
	assert_float(ProtractorFace.nice_length(0.034, 6100.0)).is_equal(200.0)
	assert_float(ProtractorFace.nice_length(0.021, 6100.0)).is_equal(100.0)
	# a real 1:50,000 sheet: 1 km is 2 cm
	assert_float(ProtractorFace.nice_length(0.021, 50000.0)).is_equal(1000.0)


func test_a_roamer_is_true_to_the_sheet() -> void:
	# 100 m on a 1:6,100 sheet is 16.4 mm of plastic; the face is PRINT_M wide
	var px := ProtractorFace.ground_px(100.0, 6100.0, 2048.0)
	assert_float(px / 2048.0 * ProtractorFace.PRINT_M).is_equal_approx(100.0 / 6100.0, 1e-6)


func test_scales_print_with_thousands_grouped() -> void:
	assert_str(ProtractorFace.grouped(6100)).is_equal("6,100")
	assert_str(ProtractorFace.grouped(250000)).is_equal("250,000")
	assert_str(ProtractorFace.grouped(200)).is_equal("200")

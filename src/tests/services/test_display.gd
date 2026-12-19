extends GdUnitTestSuite


func test_renders_at_the_chosen_size_but_never_above_the_window() -> void:
	var full_hd := Vector2i(1920, 1080)
	assert_vector(DisplayService.content_size(Vector2i(3840, 2160), full_hd)).is_equal(full_hd)
	assert_vector(DisplayService.content_size(Vector2i(1280, 720), full_hd)).is_equal(
		Vector2i(1280, 720)
	)
	assert_vector(DisplayService.content_size(Vector2i(800, 800), full_hd)).is_equal(
		Vector2i(800, 450)
	)


func test_msaa_drops_with_pixel_count() -> void:
	var base := Viewport.MSAA_8X
	assert_int(DisplayService.msaa_for(3840 * 2160, base)).is_equal(Viewport.MSAA_DISABLED)
	assert_int(DisplayService.msaa_for(1920 * 1080, base)).is_equal(Viewport.MSAA_2X)
	assert_int(DisplayService.msaa_for(1280 * 720, base)).is_equal(base)
	assert_int(DisplayService.msaa_for(1280 * 720, base, true)).is_equal(Viewport.MSAA_DISABLED)


func test_the_interface_keeps_its_size_at_any_resolution() -> void:
	assert_float(DisplayService.ui_factor(Vector2i(1920, 1080), 1.0)).is_equal(1.0)
	# 3D renders as at 1080p: a 4K window draws a quarter of its pixels, a small one all
	var uhd := Vector2i(3840, 2160)
	assert_float(DisplayService.render_scale(uhd, 1.0)).is_equal(0.5)
	assert_float(DisplayService.render_scale(uhd, 0.75)).is_equal(0.375)
	assert_float(DisplayService.render_scale(Vector2i(1280, 720), 1.0)).is_equal(1.0)
	assert_float(DisplayService.render_scale(Vector2i(3440, 1440), 1.0)).is_equal_approx(
		0.75, 0.001
	)
	assert_float(DisplayService.ui_factor(Vector2i(3840, 2160), 1.0)).is_equal(2.0)
	assert_float(DisplayService.ui_factor(Vector2i(1280, 720), 1.0)).is_equal_approx(0.667, 0.001)
	assert_float(DisplayService.ui_factor(Vector2i(3440, 1440), 1.25)).is_equal_approx(1.667, 0.001)

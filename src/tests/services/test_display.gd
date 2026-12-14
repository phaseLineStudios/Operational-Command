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

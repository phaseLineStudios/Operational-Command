extends GdUnitTestSuite


func test_every_named_icon_exists() -> void:
	for words: String in EditorIcons.FOR_TEXT:
		assert_object(EditorIcons.for_text(words)).override_failure_message(words).is_not_null()
	assert_object(EditorIcons.for_text("Import Real Terrain...")).is_not_null()
	assert_object(EditorIcons.for_text("no such words")).is_null()


func test_brush_swatches_show_the_brush() -> void:
	var road := Content.brush("primary_road")
	var img := TerrainTool.swatch(road).get_image()
	var middle := img.get_pixel(TerrainTool.SWATCH.x / 2, TerrainTool.SWATCH.y / 2)
	assert_bool(middle.is_equal_approx(TerrainTool.PAPER)).is_false()
	assert_object(TerrainTool.swatch(road)).is_same(TerrainTool.swatch(road))


func test_a_menu_has_a_backdrop_so_its_hover_text_shows() -> void:
	var button: MenuButton = auto_free(MenuButton.new())
	EditorIcons.menu(button, ["Open"], func(_i: int) -> void: pass)
	assert_bool(button.flat).is_false()
	assert_object(button.get_popup().get_item_icon(0)).is_not_null()

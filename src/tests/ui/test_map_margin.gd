extends GdUnitTestSuite
## The sheet's bottom margin: scales, guides and diagrams worked out from the terrain.


func test_bars_take_the_longest_round_bar_that_fits() -> void:
	# 100 m divisions, four of them right of zero and one left: 500 px
	var metres := ScaleBars.fit_bar(1.0, [50.0, 100.0, 200.0], 560.0)
	assert_vector(metres).is_equal(Vector2(100, 4))
	var miles := ScaleBars.fit_bar(1609.344, [0.0625, 0.125], 560.0)
	assert_vector(miles).is_equal(Vector2(0.0625, 4))
	assert_vector(ScaleBars.fit_bar(1609.344, [1.0], 560.0)).is_equal(Vector2.ZERO)
	assert_str(ScaleBars.unit_text(0.1875)).is_equal("3/16")
	assert_str(ScaleBars.unit_text(1.5)).is_equal("1 1/2")
	assert_str(ScaleBars.unit_text(300.0)).is_equal("300")


func test_slope_guide_rungs_are_true_contour_gaps() -> void:
	# 10 m contours on a 50 % slope lie 20 m apart; index contours (50 m) 100 m
	assert_float(SlopeGuide.gap_px(10.0, 50.0)).is_equal_approx(20.0, 0.001)
	assert_int(SlopeGuide.gentlest(50.0, 160.0)).is_equal(32)
	assert_float(SlopeGuide.gap_px(50.0, 32.0)).is_less_equal(160.0)


func test_conversion_graph_spans_whole_hundreds() -> void:
	assert_vector(Vector2(ConversionGraph.span(320.0, 327.0))).is_equal(Vector2(300, 600))
	assert_vector(Vector2(ConversionGraph.span(212.0, 698.0))).is_equal(Vector2(200, 700))


func test_declination_from_the_sheet_position() -> void:
	var t := TerrainData.new()
	t.width_m = 2000
	t.height_m = 2000
	t.latitude = 50.55
	t.longitude = 9.70
	t.grid_zone = "32U"  # central meridian 9° E: grid north lies east of true north
	assert_float(DeclinationDiagram.convergence_deg(t)).is_equal_approx(0.55, 0.01)
	t.grid_zone = "?"
	assert_float(DeclinationDiagram.convergence_deg(t)).is_equal(0.0)
	assert_str(DeclinationDiagram.angle_text(-1.5)).is_equal("27 MILS (1.5°) WEST")
	assert_str(DeclinationDiagram.angle_text(0.0)).is_equal("0 MILS (0.0°)")


func test_elevation_bands_sit_on_the_contour_interval() -> void:
	assert_array(ElevationGuide.band_floors(312.0, 498.0, 10, 4)).contains_exactly(
		[310, 360, 410, 460]
	)
	assert_array(ElevationGuide.band_floors(320.0, 327.0, 10, 4)).contains_exactly([320])


func test_adjoining_sheets_from_the_list_or_the_sheet_number() -> void:
	var t := TerrainData.new()
	t.sheet = "L5524"
	var around := AdjoiningSheets.neighbours(t)
	assert_str(around[0]).is_equal("L5322")
	assert_str(around[7]).is_equal("L5726")
	t.sheet = "5323"
	assert_str(AdjoiningSheets.neighbours(t)[3]).is_equal("5322")
	t.adjoining_sheets = "a, b, c, d, e, f, g, h"
	assert_str(AdjoiningSheets.neighbours(t)[4]).is_equal("e")
	t.adjoining_sheets = ""
	t.sheet = "none"
	assert_str(AdjoiningSheets.neighbours(t)[0]).is_empty()


func test_legend_lists_every_brush_under_its_heading_roads_first() -> void:
	var brushes: Dictionary[String, TerrainBrush] = {}
	for id: String in ["woodland", "trail", "primary_road", "church", "divided_highway"]:
		brushes[id] = Content.brush(id)
	var blocks := MapLegend.ordered(brushes)
	var groups: Array = blocks.map(func(b: Array) -> TerrainBrush.LegendGroup: return b[0])
	# bridges and relief are always listed: the map draws road bridges and contours itself
	(
		assert_array(groups)
		. contains_exactly(
			[
				TerrainBrush.LegendGroup.ROADS,
				TerrainBrush.LegendGroup.BRIDGES,
				TerrainBrush.LegendGroup.CULTURAL,
				TerrainBrush.LegendGroup.RELIEF,
				TerrainBrush.LegendGroup.VEGETATION,
			]
		)
	)
	assert_array(blocks[0][1]).contains_exactly(["divided_highway", "primary_road", "trail"])


func test_every_brush_has_a_legend_title() -> void:
	for id in Content.all_brushes():
		assert_str(Content.brush(id).legend_title).override_failure_message(id).is_not_empty()


func test_adjoining_index_names_the_250k_sheet() -> void:
	assert_str(AdjoiningSheets.index_250k(50.54, 9.71)).is_equal("NM 32-5")
	assert_str(AdjoiningSheets.index_250k(51.9, 6.1)).is_equal("NM 32-1")


func test_stock_number_is_the_same_every_time() -> void:
	assert_str(StockNumber.nsn("fulda_gap")).is_equal(StockNumber.nsn("fulda_gap"))
	assert_str(StockNumber.nsn("fulda_gap")).starts_with("NSN 7643-01-")


func test_grid_numbers_thin_out_when_they_would_touch() -> void:
	assert_int(MapFrame.number_step(30.0)).is_equal(1)
	assert_int(MapFrame.number_step(150.0)).is_equal(2)
	assert_int(MapFrame.number_step(450.0)).is_equal(5)
	assert_int(MapFrame.number_step(900.0)).is_equal(10)

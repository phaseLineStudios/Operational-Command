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


func test_slope_guide_gaps_are_the_interval_over_the_tangent() -> void:
	assert_float(SlopeGuide.gap_px(10.0, 45.0)).is_equal_approx(10.0, 0.001)
	assert_float(SlopeGuide.gap_px(10.0, 5.0)).is_equal_approx(114.3, 0.1)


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


func test_legend_lists_the_brushes_used_roads_first() -> void:
	var t := TerrainData.new()
	var brushes: Dictionary[String, TerrainBrush] = {}
	for id: String in ["woodland", "trail", "primary_road", "church"]:
		brushes[id] = Content.brush(id)
	for id: String in ["woodland", "trail", "primary_road"]:
		var l := TerrainLine.new()
		l.brush_id = id
		l.points = PackedVector2Array([Vector2(1, 1), Vector2(9, 9)])
		t.lines.append(l)
	var used := MapLegend.used_brushes(TerrainModel.new(t, brushes))
	assert_array(used.keys()).contains_exactly(["primary_road", "trail", "woodland"])

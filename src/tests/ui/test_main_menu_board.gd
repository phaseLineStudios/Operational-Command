extends GdUnitTestSuite
## The main menu's board and panels: clocks, formation tracks, the map projection, the teletype.


func test_clocks_show_each_zone_from_utc() -> void:
	# 1983-11-05 09:00:00 UTC
	var unix := 436870800.0
	assert_str(WorldClocks.clock_text(unix, 0.0)).is_equal("09:00:00")
	assert_str(WorldClocks.clock_text(unix, 1.0)).is_equal("10:00:00")
	assert_str(WorldClocks.clock_text(unix, -5.0)).is_equal("04:00:00")
	assert_str(WorldClocks.clock_text(unix - 10.0 * 3600.0, -5.0)).is_equal("18:00:00")


func test_berlin_lands_where_the_map_draws_it() -> void:
	var p := TheatreBoard.project(Vector2(13.40, 52.52))
	assert_float(p.x).is_equal_approx(677.0, 1.0)
	assert_float(p.y).is_equal_approx(310.0, 1.0)


func test_formations_go_out_and_back_along_their_path() -> void:
	var f: Dictionary = TheatreFormations.ALL[0]
	var path: Array = f["path"]
	var period: float = f["period"]
	var eps := Vector2.ONE * 0.001
	assert_vector(TheatreBoard.position_at(f, 0.0)).is_equal_approx(path[0], eps)
	assert_vector(TheatreBoard.position_at(f, period / 2.0)).is_equal_approx(path[-1], eps)
	assert_vector(TheatreBoard.position_at(f, period)).is_equal_approx(path[0], eps)
	var places: Array = f["places"]
	var dest: String = places[-1]
	var home: String = places[0]
	assert_str(TheatreBoard.activity_text(f, period * 0.25)).ends_with(dest)
	assert_str(TheatreBoard.activity_text(f, period * 0.75)).ends_with(home)


func test_every_formation_is_on_the_board() -> void:
	for f in TheatreFormations.ALL:
		for lonlat: Vector2 in f["path"]:
			var p := TheatreBoard.project(lonlat)
			(
				assert_bool(Rect2(0, 0, 1280, 800).has_point(p))
				. override_failure_message("%s off the board at %s" % [f["short"], p])
				. is_true()
			)


func test_teletype_keeps_only_the_newest_lines() -> void:
	var feed: TeletypeFeed = auto_free(TeletypeFeed.new())
	feed.max_lines = 3
	add_child(feed)
	for i in 6:
		feed.add_line("MSG %d" % i, false)
	var texts: Array[String] = []
	for c in feed.get_children():
		if c is Label:
			texts.append((c as Label).text.get_slice("  ", 1))
	assert_array(texts).is_equal(["MSG 3", "MSG 4", "MSG 5"])

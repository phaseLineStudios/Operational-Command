extends GdUnitTestSuite
## Grammar and parser: every order type and the ways of saying where.

var grammar: RadioGrammar
var parser: OrdersParser


func before_test() -> void:
	grammar = RadioGrammar.new()
	grammar.add_callsign("BORIS")
	grammar.add_place("Kleine Sinn", Vector2(300, 400))
	parser = OrdersParser.new(grammar)


func _one(text: String) -> RadioOrder:
	var orders := parser.parse(text)
	assert_int(orders.size()).override_failure_message("%s -> %s" % [text, orders]).is_equal(1)
	return orders[0] if not orders.is_empty() else RadioOrder.new()


func test_move_by_direction_and_distance() -> void:
	var o := _one("Alpha, move north five hundred metres, over.")
	assert_str(o.callsign).is_equal("ALPHA")
	assert_int(o.kind).is_equal(RadioOrder.Kind.MOVE)
	assert_vector(o.direction).is_equal(Vector2(0, -1))
	assert_float(o.distance_m()).is_equal(500.0)
	o = _one("bravo advance south east two clicks")
	assert_vector(o.direction).is_equal_approx(Vector2(0.7071, 0.7071), Vector2(0.001, 0.001))
	assert_float(o.distance_m()).is_equal(2000.0)
	assert_float(_one("charlie head west 3 km").distance_m()).is_equal(3000.0)
	assert_float(_one("delta move east 2 squares").distance_m()).is_equal(200.0)


func test_numbers() -> void:
	assert_float(_one("alpha move north two thousand five hundred metres").distance).is_equal(
		2500.0
	)
	assert_float(_one("alpha move north twenty five metres").distance).is_equal(25.0)
	assert_float(_one("alpha move north five zero zero").distance).is_equal(500.0)
	assert_float(_one("alpha move north one hundred fifty metres").distance).is_equal(150.0)
	assert_float(_one("alpha move north 750 m").distance).is_equal(750.0)


func test_words_the_speech_model_mishears() -> void:
	assert_float(_one("alpha move north free hundred metres").distance).is_equal(300.0)
	assert_float(_one("alpha move north tree hundred metres").distance).is_equal(300.0)
	assert_float(_one("alpha move north fife hundred metres").distance).is_equal(500.0)
	assert_str(_one("bravo fire grid free free four fife two free").grid).is_equal("334523")
	assert_int(_one("delta weapons free").kind).is_equal(RadioOrder.Kind.OPEN_FIRE)
	assert_str(_one("alpha move two kleine sinn").place_name).is_equal("Kleine Sinn")
	assert_str(_one("alpha move two bravo").target_callsign).is_equal("BRAVO")
	assert_str(_one("alpha move two grid one two three four five six").grid).is_equal("123456")
	assert_float(_one("alpha move north two hundred metres").distance).is_equal(200.0)


func test_grid_keeps_leading_zeros() -> void:
	assert_str(_one("charlie move to grid zero four five six seven eight").grid).is_equal("045678")
	assert_str(_one("charlie move grid 123456").grid).is_equal("123456")
	assert_str(_one("charlie move grid one two three four five six seven eight").grid).is_equal(
		"12345678"
	)


func test_places_units_and_bare_destinations() -> void:
	var o := _one("alpha move to kleine sinn")
	assert_vector(o.place_m).is_equal(Vector2(300, 400))
	assert_str(o.place_name).is_equal("Kleine Sinn")
	assert_str(_one("alpha attack boris").target_callsign).is_equal("BORIS")
	assert_str(_one("alpha move to bravo").target_callsign).is_equal("BRAVO")
	o = _one("alpha north 500 metres")
	assert_int(o.kind).is_equal(RadioOrder.Kind.MOVE)
	assert_bool(_one("alpha move direct north 500").direct).is_true()


func test_several_orders_in_one_transmission() -> void:
	var orders := parser.parse("alpha move north 500 metres bravo hold")
	assert_int(orders.size()).is_equal(2)
	assert_str(orders[1].callsign).is_equal("BRAVO")
	assert_int(orders[1].kind).is_equal(RadioOrder.Kind.HOLD)
	orders = parser.parse("alpha move north 500 metres then defend")
	assert_int(orders.size()).is_equal(2)
	assert_str(orders[1].callsign).is_equal("ALPHA")
	assert_int(orders[1].kind).is_equal(RadioOrder.Kind.DEFEND)
	# Callsigns in a row before the action all get it.
	orders = parser.parse("Alpha, Bravo, Charlie, move to Kleine Sinn by road")
	(
		assert_array(orders.map(func(o: RadioOrder) -> String: return o.callsign))
		. is_equal(["ALPHA", "BRAVO", "CHARLIE"])
	)
	for o in orders:
		assert_vector(o.place_m).is_equal(Vector2(300, 400))
		assert_int(o.route).is_equal(PathGrid.Route.ROADS)
	orders = parser.parse("alpha and bravo move north 500 then defend")
	(
		assert_array(orders.map(func(o: RadioOrder) -> String: return o.callsign))
		. is_equal(["ALPHA", "BRAVO", "ALPHA", "BRAVO"])
	)
	(
		assert_array(orders.map(func(o: RadioOrder) -> int: return o.kind))
		. is_equal(
			[
				RadioOrder.Kind.MOVE,
				RadioOrder.Kind.MOVE,
				RadioOrder.Kind.DEFEND,
				RadioOrder.Kind.DEFEND
			]
		)
	)
	assert_str(_one("all stations, hold").callsign).is_equal(RadioOrder.EVERYONE)
	assert_str(_one("All units move to Kleine Sinn").callsign).is_equal(RadioOrder.EVERYONE)
	assert_str(_one("all call signs report status").callsign).is_equal(RadioOrder.EVERYONE)
	assert_str(_one("all callsigns, hold").callsign).is_equal(RadioOrder.EVERYONE)


func test_orders_without_callsign_or_content_are_dropped() -> void:
	assert_array(parser.parse("move north 500 metres")).is_empty()
	assert_array(parser.parse("alpha")).is_empty()
	assert_array(parser.parse("")).is_empty()
	assert_array(parser.parse("[unk] over")).is_empty()


func test_every_kind() -> void:
	var kinds := {
		"alpha hold": RadioOrder.Kind.HOLD,
		"alpha cancel": RadioOrder.Kind.CANCEL,
		"alpha attack north 300": RadioOrder.Kind.ATTACK,
		"alpha defend": RadioOrder.Kind.DEFEND,
		"alpha recon east 1 km": RadioOrder.Kind.RECON,
		"alpha fire grid 123456": RadioOrder.Kind.FIRE,
		"alpha report": RadioOrder.Kind.REPORT,
		"alpha lay mines": RadioOrder.Kind.ENGINEER,
		"alpha retreat": RadioOrder.Kind.RETREAT,
		"alpha fall back": RadioOrder.Kind.RETREAT,
		"alpha pull back": RadioOrder.Kind.RETREAT,
		"alpha withdraw": RadioOrder.Kind.RETREAT,
	}
	for text: String in kinds:
		assert_int(_one(text).kind).override_failure_message(text).is_equal(kinds[text])


func test_dismount_and_mount_up() -> void:
	assert_int(_one("alpha dismount").kind).is_equal(RadioOrder.Kind.DISMOUNT)
	assert_int(_one("alpha debus").kind).is_equal(RadioOrder.Kind.DISMOUNT)
	assert_int(_one("alpha mount up").kind).is_equal(RadioOrder.Kind.MOUNT)
	assert_int(_one("alpha get in").kind).is_equal(RadioOrder.Kind.MOUNT)


func test_fire_missions() -> void:
	var o := _one("mike fire smoke grid 123456 three rounds")
	assert_int(o.fire_kind).is_equal(SimOrders.FireKind.SMOKE)
	assert_int(o.rounds).is_equal(3)
	assert_str(o.grid).is_equal("123456")
	assert_int(_one("mike fire illumination north 2000").fire_kind).is_equal(
		SimOrders.FireKind.ILLUM
	)
	o = _one("mike fire high explosive grid 123456")
	assert_int(o.fire_kind).is_equal(SimOrders.FireKind.HE)
	assert_int(o.rounds).is_equal(1)


func test_distance_then_rounds() -> void:
	var o := _one("mike fire north 2000 three rounds")
	assert_float(o.distance_m()).is_equal(2000.0)
	assert_int(o.rounds).is_equal(3)
	o = _one("mike fire north five zero zero three rounds")
	assert_float(o.distance_m()).is_equal(500.0)
	assert_int(o.rounds).is_equal(3)
	o = _one("mike fire north 500 metres one zero rounds")
	assert_int(o.rounds).is_equal(10)


func test_fire_discipline() -> void:
	var kinds := {
		"alpha hold fire": RadioOrder.Kind.HOLD_FIRE,
		"alpha cease fire": RadioOrder.Kind.HOLD_FIRE,
		"alpha weapons hold": RadioOrder.Kind.HOLD_FIRE,
		"alpha open fire": RadioOrder.Kind.OPEN_FIRE,
		"alpha weapons free": RadioOrder.Kind.OPEN_FIRE,
		"alpha fire at will": RadioOrder.Kind.OPEN_FIRE,
		"alpha return fire only": RadioOrder.Kind.RETURN_FIRE,
		"alpha weapons tight": RadioOrder.Kind.RETURN_FIRE,
	}
	for text: String in kinds:
		assert_int(_one(text).kind).override_failure_message(text).is_equal(kinds[text])


func test_reports() -> void:
	assert_int(_one("alpha sit rep").report).is_equal(RadioOrder.ReportKind.STATUS)
	assert_int(_one("alpha report position").report).is_equal(RadioOrder.ReportKind.POSITION)
	assert_int(_one("alpha report contacts").report).is_equal(RadioOrder.ReportKind.CONTACT)
	assert_int(_one("alpha report fuel").report).is_equal(RadioOrder.ReportKind.SUPPLY)


func test_engineer_tasks() -> void:
	assert_int(_one("echo lay mines grid 123456").engineer_task).is_equal(EngineerTask.Kind.MINE)
	assert_int(_one("echo build a bridge").engineer_task).is_equal(EngineerTask.Kind.BRIDGE)
	assert_int(_one("echo blow the bridge").engineer_task).is_equal(EngineerTask.Kind.DEMOLITION)
	assert_int(_one("echo place charges").engineer_task).is_equal(EngineerTask.Kind.DEMOLITION)
	var clear := _one("echo clear the minefield grid 123456")
	assert_int(clear.kind).is_equal(RadioOrder.Kind.ENGINEER)
	assert_int(clear.engineer_task).is_equal(EngineerTask.Kind.CLEAR)
	assert_int(_one("echo breach the mines").engineer_task).is_equal(EngineerTask.Kind.CLEAR)


func test_retreat_distance_and_routes() -> void:
	assert_float(_one("alpha pull back 300 metres").distance_m()).is_equal(300.0)
	assert_int(_one("alpha move north 1 km").route).is_equal(-1)
	assert_int(_one("alpha move north 1 km stick to roads").route).is_equal(PathGrid.Route.ROADS)
	assert_int(_one("alpha move north 1 km proceed cautiously").route).is_equal(
		PathGrid.Route.COVER
	)
	assert_int(_one("alpha move north 1 km shortest route").route).is_equal(PathGrid.Route.SHORTEST)


func test_spoken_forms() -> void:
	assert_str(_one("x ray hold").callsign).is_equal("XRAY")
	assert_str(_one("x-ray hold").callsign).is_equal("XRAY")
	assert_str(_one("juliet hold").callsign).is_equal("JULIETT")
	assert_vector(_one("alpha move north-west 100").direction).is_equal_approx(
		Vector2(-0.7071, -0.7071), Vector2(0.001, 0.001)
	)


func test_custom_commands() -> void:
	var check := CustomCommand.new()
	check.keyword = "radio check"
	grammar.add_custom(check)
	var orders := parser.parse("alpha radio check over")
	assert_int(orders.size()).is_equal(1)
	assert_int(orders[0].kind).is_equal(RadioOrder.Kind.CUSTOM)
	assert_object(orders[0].custom).is_same(check)
	var routed := CustomCommand.new()
	routed.keyword = "execute plan"
	routed.route_as_order = true
	grammar.add_custom(routed)
	orders = parser.parse("alpha execute plan move north 500")
	assert_int(orders.size()).is_equal(2)
	assert_int(orders[0].kind).is_equal(RadioOrder.Kind.MOVE)
	assert_int(orders[1].kind).is_equal(RadioOrder.Kind.CUSTOM)


func test_vocabulary_has_only_words_the_speech_model_knows() -> void:
	var vocab := grammar.vocabulary()
	assert_str(vocab[vocab.size() - 1]).is_equal("[unk]")
	for w: String in ["x", "ray", "sit", "rep", "kleine", "sinn", "boris", "fall", "back"]:
		assert_bool(w in vocab).override_failure_message(w).is_true()
	for w: String in ["xray", "sitrep", "northeast"]:
		assert_bool(w in vocab).override_failure_message(w).is_false()
	var missing := SpeechVocabulary.missing(vocab)
	assert_array(Array(missing)).is_empty()


func test_subtitles_show_numbers_as_digits() -> void:
	assert_str(parser.with_digits("Alpha move north five hundred meters")).is_equal(
		"alpha move north 500 meters"
	)
	assert_str(parser.with_digits("grid six two one eight five four")).is_equal("grid 621854")
	assert_str(parser.with_digits("bravo report status")).is_equal("bravo report status")

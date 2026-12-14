extends GdUnitTestSuite

var _log: LogService


func before_test() -> void:
	_log = auto_free(LogService.new())


func test_entries_below_min_level_are_dropped() -> void:
	_log.min_level = LogEntry.Level.INFO
	_log.debug("Test", "hidden")
	_log.info("Test", "shown")
	var history := _log.get_history()
	assert_int(history.size()).is_equal(1)
	assert_str(history[0].message).is_equal("shown")


func test_history_is_bounded_and_keeps_newest() -> void:
	_log.history_size = 3
	for i in 5:
		_log.info("Test", str(i))
	var messages: Array[String] = []
	for entry in _log.get_history():
		messages.append(entry.message)
	assert_array(messages).is_equal(["2", "3", "4"])


func test_entry_logged_signal_carries_entry() -> void:
	var received: Array[LogEntry] = []
	_log.entry_logged.connect(func(e: LogEntry) -> void: received.append(e))
	_log.info("Sim", "tick")
	assert_int(received.size()).is_equal(1)
	assert_int(received[0].level).is_equal(LogEntry.Level.INFO)
	assert_str(received[0].category).is_equal("Sim")


func test_get_history_returns_copy() -> void:
	_log.info("Test", "a")
	_log.get_history().clear()
	assert_int(_log.get_history().size()).is_equal(1)


func test_format_includes_level_category_and_message() -> void:
	var entry := LogEntry.new(LogEntry.Level.WARN, "Fuel", "low", 1500)
	assert_str(entry.format()).is_equal("[    1.500] WARN  Fuel: low")


func test_engine_output_joins_the_history_once() -> void:
	add_child(_log)
	_log.info("Test", "own line")
	print("engine line")
	push_warning("engine warning")
	await get_tree().process_frame
	var lines: Array[String] = []
	for entry in _log.get_history():
		lines.append("%s %s" % [entry.category, entry.message.get_slice(" (", 0)])
	assert_array(lines).contains(["Test own line", "Engine engine line", "Engine engine warning"])
	assert_int(lines.count("Engine own line")).is_equal(0)

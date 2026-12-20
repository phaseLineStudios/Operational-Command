extends GdUnitTestSuite

var _table: HQTable


func before() -> void:
	var scene: PackedScene = load("res://ui/table/hq_table.tscn")
	_table = scene.instantiate()
	add_child(_table)
	await _table.loaded
	while _table.mission.triggers.current_dialog():  # the scenario's opening dialogs
		_table.mission.triggers.close_dialog()


func after() -> void:
	_table.free()


func test_blocks_fill_pages_without_splitting() -> void:
	var tops := PackedFloat32Array([0, 100, 200, 250, 600])
	var runs := DocumentFace.page_runs(tops, 200.0)
	assert_array(runs).is_equal([Vector2i(0, 2), Vector2i(2, 3), Vector2i(3, 4)])


func test_briefing_marks_objective_states() -> void:
	var m := _table.mission
	var briefing := Content.scenario(_table.scenario_id).briefing
	var first := briefing.objectives[0]
	m.objectives.set_state(first.id, MissionObjectives.State.SUCCESS)
	var pages := TableDocuments.briefing_pages(briefing, m.objectives)
	assert_str("\n".join(pages[1])).contains("[✓] " + first.title)
	assert_str("\n".join(pages[0])).contains("FRAGMENTARY ORDER")


func test_transcript_shows_the_newest_first_and_a_reader_stays_put() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var docs: TableDocuments = _table.get_node("%Documents")
	var paper: TableProp = _table.get_node("%TranscriptDoc")
	var face: DocumentFace = paper.document_viewport.get_child(0)
	for i in 30:
		docs.add_transcript("ALPHA", "moving out, entry %d" % i)
	assert_int(face.page_count()).is_greater(1)
	assert_int(face.page).is_equal(0)
	var page: RichTextLabel = face.get_node("%PaperContent")
	assert_str(page.text).contains("entry 29")  # the newest first
	assert_str(face.pages()[-1]).contains("entry 0")
	face.turn(1)
	docs.add_transcript("BRAVO", "contact")
	assert_int(face.page).is_equal(1)  # a reader of old pages stays put
	face.turn(-1)
	assert_str(page.text.split("[BRAVO]")[0]).not_contains("entry")  # on top


func test_typed_order_goes_out_and_is_written_down() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var paper: TableProp = _table.get_node("%TranscriptDoc")
	var face: DocumentFace = paper.document_viewport.get_child(0)
	face.turn(-face.page_count())  # the newest page
	var subtitles: RadioSubtitles = _table.get_node("%RadioSubtitles")
	subtitles.typed.emit("Alpha move north five hundred meters")
	assert_str(_table.mission.radio.last_transmission).is_equal(
		"Alpha move north five hundred meters"
	)
	var label: Label = subtitles.get_node("%SubtitleLabel")
	assert_str(label.text).is_equal("alpha move north 500 meters")
	var page: RichTextLabel = face.get_node("%PaperContent")
	assert_str(page.text).contains("[PLAYER]")


func test_script_dialog_pauses_points_and_closes() -> void:
	var world := _table.mission.world
	_table.clock.set_speed(TableClock.Speed.NORMAL)
	var d := ScriptDialog.new("Call the radio.", true, Vector2.INF, "%Radio")
	_table.mission.triggers.open_dialog(d)
	var dialog: MissionDialog = _table.get_node("%MissionDialog")
	assert_bool(dialog.visible).is_true()
	assert_int(world.state).is_equal(SimWorld.State.PAUSED)
	var ok: Button = dialog.get_node("%OkButton")
	ok.pressed.emit()
	assert_bool(dialog.visible).is_false()
	assert_bool(d.closed).is_true()
	assert_int(world.state).is_equal(SimWorld.State.RUNNING)
	_table.clock.set_speed(TableClock.Speed.PAUSED)


func test_a_dialog_leaves_an_order_being_typed_alone() -> void:
	var subtitles: RadioSubtitles = _table.get_node("%RadioSubtitles")
	subtitles.open_typing()
	var field: LineEdit = subtitles.get_node("%TypedOrder")
	_table.mission.triggers.open_dialog(ScriptDialog.new("Hello.", false, Vector2.INF, ""))
	assert_object(field.get_viewport().gui_get_focus_owner()).is_same(field)
	var ok: Button = _table.get_node("%MissionDialog").get_node("%OkButton")
	ok.pressed.emit()


func test_dialog_line_leaves_the_box_toward_the_point() -> void:
	var box := Rect2(0, 0, 100, 50)
	assert_vector(MissionDialog.edge_toward(box, Vector2(250, 25))).is_equal(Vector2(100, 25))
	assert_vector(MissionDialog.edge_toward(box, Vector2(50, -100))).is_equal(Vector2(50, 0))
	assert_vector(MissionDialog.edge_toward(box, Vector2(10, 10))).is_equal(Vector2(50, 25))


func test_closing_a_dialog_keeps_the_clock_paused() -> void:
	var world := _table.mission.world
	_table.clock.set_speed(TableClock.Speed.NORMAL)
	_table.mission.triggers.open_dialog(ScriptDialog.new("Wait.", true, Vector2.INF, ""))
	_table.clock.set_speed(TableClock.Speed.PAUSED)
	var ok: Button = _table.get_node("%MissionDialog").get_node("%OkButton")
	ok.pressed.emit()
	assert_int(world.state).is_equal(SimWorld.State.PAUSED)


func test_the_map_marks_only_minefields_the_player_knows() -> void:
	var w := _table.mission.world
	var own := SimZone.new(SimZone.Kind.MINEFIELD, Vector2(500, 500), 50.0, Stance.Side.FRIEND, INF)
	var enemy := SimZone.new(
		SimZone.Kind.MINEFIELD, Vector2(800, 500), 50.0, Stance.Side.ENEMY, INF
	)
	w.add_zone(own)
	w.add_zone(enemy)
	w.events.minefield_changed.emit(own)
	var layer: MinefieldLayer = _table.map.map.get_node("Terrain/Minefields")
	assert_array(layer._fields).is_equal([own])
	enemy.spot(Stance.Side.FRIEND)
	w.events.minefield_changed.emit(enemy)
	assert_array(layer._fields).is_equal([own, enemy])
	w.zones.erase(own)
	w.zones.erase(enemy)
	w.events.minefield_changed.emit(enemy)
	assert_array(layer._fields).is_empty()


func test_intel_lists_the_briefing_items() -> void:
	assert_str(TableDocuments.intel_blocks(Briefing.new())[1]).contains("No intelligence items")
	var b := Briefing.new()
	var doc := IntelItem.new()
	doc.id = "doc"
	doc.title = "Enemy strength"
	doc.content_path = "res://tests/ui/intel_tmp.txt"
	var pic := IntelItem.new()
	pic.id = "pic"
	pic.title = "Bridge photo"
	pic.kind = IntelItem.Kind.IMAGE
	pic.content_path = "res://icon.png"
	b.intel_items.assign([doc, pic])
	var f := FileAccess.open(doc.content_path, FileAccess.WRITE)
	f.store_string("Two companies of motor rifles.\n")
	f.close()
	var blocks := TableDocuments.intel_blocks(b)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(doc.content_path))
	assert_int(blocks.size()).is_equal(3)
	assert_str(blocks[1]).contains("ENEMY STRENGTH").contains("Two companies of motor rifles.")
	assert_str(blocks[2]).contains("BRIDGE PHOTO").contains("[img width=")


func test_a_dialog_the_mission_closes_leaves_the_table() -> void:
	_table.mission.triggers.open_dialog(
		ScriptDialog.new("Closed by the script.", false, Vector2.INF, "")
	)
	var dialog: MissionDialog = _table.get_node("%MissionDialog")
	assert_bool(dialog.visible).is_true()
	_table.mission.triggers.close_dialog()
	assert_bool(dialog.visible).is_false()


func test_hints_come_back_on_the_recall_key_and_stay_on_the_transcript() -> void:
	var dialog: MissionDialog = _table.get_node("%MissionDialog")
	var text: RichTextLabel = dialog.get_node("%DialogText")
	var ok: Button = dialog.get_node("%OkButton")
	var triggers := _table.mission.triggers
	for hint: String in ["First hint.", "Second hint."]:
		triggers.open_dialog(ScriptDialog.new(hint, false, Vector2.INF, ""))
		ok.pressed.emit()
	var recall := func() -> void:
		var ev := InputEventAction.new()
		ev.action = &"recall_hint"
		ev.pressed = true
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
	recall.call()
	assert_bool(dialog.visible).is_true()
	assert_str(text.text).is_equal("Second hint.")
	recall.call()
	assert_str(text.text).is_equal("First hint.")
	ok.pressed.emit()  # a hint shown again closes on its own: the mission waits on nothing
	assert_bool(dialog.visible).is_false()
	recall.call()
	var real := ScriptDialog.new("Third hint.", false, Vector2.INF, "")
	triggers.open_dialog(real)  # the mission's own dialog takes the box over
	assert_str(text.text).is_equal("Third hint.")
	recall.call()  # and is not covered while the mission waits on it
	assert_str(text.text).is_equal("Third hint.")
	ok.pressed.emit()
	assert_bool(real.closed).is_true()
	var log := " ".join(_table.documents.transcript_entries())
	assert_str(log).contains("[HINT]\nSecond hint.")


func test_jamming_loops_its_own_sound_and_gives_nothing_away() -> void:
	var radio: TableRadio = _table.get_node("%RadioController")
	var plain := radio.noise.stream
	var said: Array[String] = []
	var hear := func(_s: String, text: String) -> void: said.append(text)
	radio.replied.connect(hear)
	_table.mission.radio.jam(30.0)
	var wav := radio.noise.stream as AudioStreamWAV
	assert_object(wav).is_same(radio.jamming)
	assert_int(wav.loop_mode).is_not_equal(AudioStreamWAV.LOOP_DISABLED)  # a jam lasts long
	radio.send("alpha move north 500 metres")
	_table.mission.radio.jam(0.0)
	radio.replied.disconnect(hear)
	assert_array(said).is_empty()  # no subtitle says the net is jammed
	assert_object(radio.noise.stream).is_same(plain)


func test_counters_placed_on_one_spot_stack_on_top_of_the_map() -> void:
	var map: Node3D = _table.get_node("%Map")
	var at := map.global_position + Vector3(0.05, 0.05, 0.05)
	var placed: Array[UnitCounter] = []
	for i in 4:
		var c := _table.counters.place(
			MilSymbol.Affiliation.ENEMY, UnitData.Kind.ARMOR, UnitData.Size.PLATOON, "T%d" % i, at
		)
		c.global_position += Vector3(0.003 * i, 0.0, 0.0)  # nearly on top of each other
		placed.append(c)
	for f in 480:  # 4 s at 120 Hz
		await get_tree().physics_frame
	for c in placed:
		var bottom := c.global_position.y - 0.0011  # half its thickness
		assert_float(bottom).override_failure_message("under the map").is_greater(
			map.global_position.y
		)
	var inner := BoxShape3D.new()  # a counter's box, a little smaller: touching is no overlap
	inner.size = Vector3(0.0214, 0.0016, 0.0214)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = inner
	query.collision_mask = TableProp.LAYER
	var space := map.get_world_3d().direct_space_state
	for c in placed:
		query.transform = c.global_transform
		query.exclude = [c.get_rid()]
		var hits := space.intersect_shape(query)
		assert_array(hits).override_failure_message("%s inside another" % c.callsign).is_empty()
	for c in placed:
		c.queue_free()


func test_a_counter_dropped_on_another_sounds() -> void:
	var at := _table.map.mesh.global_position + Vector3(-0.05, 0.013, 0.05)
	var placed: Array[UnitCounter] = []
	var heard := false
	for i in 2:
		var c := _table.counters.place(
			MilSymbol.Affiliation.FRIEND, UnitData.Kind.ARMOR, UnitData.Size.PLATOON, "S%d" % i, at
		)
		placed.append(c)
		var sound: AudioStreamPlayer3D = (
			c.find_children("*", "AudioStreamPlayer3D", false, false)[0]
		)
		heard = false
		for f in 120:
			await get_tree().physics_frame
			heard = heard or sound.playing
	assert_bool(heard).override_failure_message("landing on a counter is silent").is_true()
	for c in placed:
		c.queue_free()

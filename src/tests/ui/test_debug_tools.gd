extends GdUnitTestSuite

const FIXTURE := preload("res://tests/domain/sim/sim_fixture.gd")


func test_frame_history_keeps_the_last_frames() -> void:
	var h := FrameHistory.new()
	assert_float(h.average()).is_equal(0.0)
	for i in FrameHistory.SIZE + 10:
		h.push(float(i))
	assert_int(h.values.size()).is_equal(FrameHistory.SIZE)
	assert_float(h.lowest()).is_equal(10.0)
	assert_float(h.highest()).is_equal(float(FrameHistory.SIZE + 9))
	assert_float(h.last()).is_equal(float(FrameHistory.SIZE + 9))


func test_metrics_table_lists_each_time() -> void:
	var display: MetricsDisplay = auto_free(MetricsDisplay.new())
	display.history["CPU"].push(4.0)
	display.history["CPU"].push(6.0)
	var text := MetricsDisplay.table_text(display.history)
	assert_str(text).contains("CPU      5.00   4.00   6.00   6.00")
	assert_str(text).contains("GPU")


func test_profile_counts_nodes_and_meshes() -> void:
	var root: Node3D = auto_free(Node3D.new())
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	root.add_child(mesh)
	root.add_child(Node.new())
	var text := FrameProfile.report(root)
	assert_str(text).contains("Nodes 3, meshes 1")
	assert_str(text).contains("1 surfaces")


func test_combat_loop_runs_while_units_fire() -> void:
	var sounds: CombatSounds = auto_free(CombatSounds.new())
	sounds.fade_s = 0.1
	add_child(sounds)
	var events := SimEvents.new()
	sounds.listen(events)
	events.unit_fired.emit(null, null, Ammo.Type.SMALL_ARMS)
	assert_bool(sounds.fighting).is_true()
	await get_tree().create_timer(0.3).timeout
	assert_bool(sounds.fighting).is_false()


func test_log_tab_filters_by_level_and_category() -> void:
	var entries: Array[LogEntry] = [
		LogEntry.new(LogEntry.Level.INFO, "Radio", "heard", 0),
		LogEntry.new(LogEntry.Level.ERROR, "Content", "missing", 0),
		LogEntry.new(LogEntry.Level.DEBUG, "Radio", "noise", 0),
	]
	var levels: Array[LogEntry.Level] = [LogEntry.Level.INFO, LogEntry.Level.ERROR]
	assert_int(DebugLogTab.lines(entries, levels, "").size()).is_equal(2)
	var radio := DebugLogTab.lines(entries, levels, "radio")
	assert_int(radio.size()).is_equal(1)
	assert_str(radio[0]).contains("heard")


func test_scene_options_find_debug_switches_and_their_docs() -> void:
	var overlay: SimOverlay = auto_free(SimOverlay.new())
	var props := DebugSceneOptions.debug_props(overlay)
	assert_array(props).contains(["debug_sim_overlay", "show_paths", "debug_path_grid"])
	assert_array(props).not_contains(["mouse_filter"])
	var source := (overlay.get_script() as Script).source_code
	assert_str(DebugSceneOptions.doc_comment(source, "show_paths")).is_equal(
		"Planned movement paths."
	)


func test_scene_loader_lists_game_scenes_only() -> void:
	var paths := DebugMenu.scene_paths()
	assert_bool("res://ui/table/hq_table.tscn" in paths).is_true()
	for p in paths:
		assert_bool(p.begins_with("res://addons") or p.begins_with("res://tests")).is_false()


func test_overlay_labels_show_order_stance_and_state() -> void:
	var fx := FIXTURE.new()
	var w := fx.world()
	var u := fx.add(w, FIXTURE.infantry(), Vector2(100, 100))
	u.hazard = SimUnit.Hazard.BOGGED
	var lines := SimOverlay.label_lines(u, "MOVE")
	assert_str(lines[0]).is_equal(u.callsign + " — MOVE")
	assert_str(lines[1]).contains(" / ")
	assert_str(lines[2]).contains("bogged")


func test_save_editor_writes_each_change() -> void:
	var old_saves := Session.saves
	var old_save := Session.save
	Session.saves = SaveStore.new("user://test_debug_saves")
	var save := CampaignSave.new()
	save.save_id = "debug_test"
	save.save_name = "Before"
	save.campaign_id = "nato_1985_west_ger"
	Session.save = save
	var tab: DebugSaveEditor = auto_free(DebugSaveEditor.new())
	add_child(tab)
	tab.refresh()
	tab._change(func() -> void: save.unit_states["infantry_plt_1"] = UnitState.new())
	var back := Session.saves.list("nato_1985_west_ger")
	assert_int(back.size()).is_equal(1)
	assert_bool(back[0].unit_states.has("infantry_plt_1")).is_true()
	Session.saves.delete(save.save_id)
	Session.saves = old_saves
	Session.save = old_save

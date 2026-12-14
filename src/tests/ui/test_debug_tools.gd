extends GdUnitTestSuite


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

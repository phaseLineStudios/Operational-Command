extends GdUnitTestSuite

const DIR := "res://data/scenarios"
## Old-format scenarios kept only to test loading them.
const LEGACY := "res://tests/data/legacy"


func _load(file: String, dir := DIR) -> ScenarioData:
	var result := DataFile.read("%s/%s" % [dir, file], ScenarioData.migrator())
	assert_str(result.error).is_empty()
	var scenario := ScenarioData.from_dict(result.reader)
	assert_array(result.reader.issues).is_empty()
	return scenario


func _files() -> Array:
	return Array(DirAccess.get_files_at(DIR)).filter(
		func(f: String) -> bool: return f.ends_with(".json")
	)


func test_every_scenario_loads_and_round_trips() -> void:
	assert_int(_files().size()).is_greater(0)
	for file: String in _files():
		var s := _load(file)
		var reader := DictReader.new(s.to_dict())
		var again := ScenarioData.from_dict(reader)
		assert_array(reader.issues).is_empty()
		assert_dict(again.to_dict()).is_equal(s.to_dict())


func test_references_resolve() -> void:
	for file: String in _files():
		var s := _load(file)
		if s.terrain_id != "":
			(
				assert_bool(FileAccess.file_exists("res://data/terrains/%s.json" % s.terrain_id))
				. is_true()
			)
		var unit_ids: Array[String] = s.deployment.recruit_ids.duplicate()
		unit_ids.append_array(s.units.map(func(u: PlacedUnit) -> String: return u.unit_id))
		for unit_id in unit_ids:
			var path := "res://data/units/%s.json" % unit_id
			assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()
		for t in s.triggers:
			for i in t.synced_units:
				assert_int(i).is_between(0, s.units.size() - 1)
			for i in t.synced_tasks:
				assert_int(i).is_between(0, s.tasks.size() - 1)
		for task in s.tasks:
			assert_int(task.unit_index).is_between(0, s.units.size() - 1)
			assert_int(task.next_index).is_between(-1, s.tasks.size() - 1)
		for c in s.custom_commands:
			assert_object(s.find_trigger(c.trigger_id)).is_not_null()


func test_crested_cap_details() -> void:
	var s := _load("us_crested_cap_old.json", LEGACY)
	assert_str(s.terrain_id).is_not_empty()
	assert_int(s.subtitles.size()).is_equal(10)
	assert_float(s.subtitles[0].start_time).is_equal(12.0)
	assert_object(s.tasks[0]).is_instanceof(SetCombatModeTask)
	assert_int((s.tasks[0] as SetCombatModeTask).combat_mode).is_equal(Stance.CombatMode.OPEN_FIRE)
	assert_int(s.deployment.ammo_pools[Ammo.Type.SMALL_ARMS]).is_equal(10000)
	assert_int(s.deployment.repair_points).is_equal(10)  # was an equipment pool of 100 %
	assert_int(s.briefing.objectives.size()).is_greater(1)
	assert_int(s.units[2].side).is_equal(Stance.Side.ENEMY)


func test_rhine_bridge_tasks_keep_params() -> void:
	var s := _load("Rhine_Bridge.json", LEGACY)
	var defend: Array = s.tasks.filter(func(t: ScenarioTask) -> bool: return t is DefendTask)
	assert_int(defend.size()).is_greater(0)
	assert_float((defend[0] as DefendTask).radius_m).is_equal(100.0)
	assert_array(s.triggers[2].synced_units).is_equal([1, 0, 2, 3])


func test_terrain_path_becomes_terrain_id() -> void:
	assert_str(_load("us_border_probe.json", LEGACY).terrain_id).is_equal("fulda_gap")


func test_flat_layout_keeps_slots() -> void:
	var s := _load("berlin_airlift.json")
	assert_int(s.deployment.slots.size()).is_greater(0)
	assert_int(s.deployment.unit_points).is_equal(1250)
	assert_vector(s.map_position).is_equal(Vector2(0.6, 0.3))


func test_start_time_from_datetime() -> void:
	var migrated := ScenarioData.migrator().migrate(
		{"datetime": {"year": 1984, "month": 9, "day": 22, "hour": 5, "minute": 30}}
	)
	var s := ScenarioData.from_dict(DictReader.new(migrated.data))
	assert_str(s.start_time).is_equal("1984-09-22T05:30:00")


func test_placed_unit_state_is_dropped() -> void:
	var migrated := ScenarioData.migrator().migrate(
		{"content": {"units": [{"id": "u", "affiliation": 0, "state": {"state_strength": 0.0}}]}}
	)
	var units: Array = migrated.data["units"]
	assert_dict(units[0]).not_contains_keys(["state"])


func test_unknown_task_keeps_its_position_and_data() -> void:
	var raw := {
		"tasks":
		[
			{"type": "move", "id": "a", "next_index": 1},
			{"type": "attack", "id": "b", "aggression": 3, "next_index": 2},
			{"type": "wait", "id": "c", "duration_s": 5.0},
		],
		"drawings": [{"type": "sticker", "id": "d"}],
		"schema_version": 1,
	}
	var reader := DictReader.new(raw)
	var s := ScenarioData.from_dict(reader)
	assert_array(reader.issues).has_size(2)
	assert_int(s.tasks.size()).is_equal(3)
	assert_object(s.tasks[2]).is_instanceof(WaitTask)
	assert_int(s.tasks[1].next_index).is_equal(2)
	assert_dict(s.tasks[1].to_dict()).contains_key_value("aggression", 3)
	assert_str(s.drawings[0].to_dict()["type"]).is_equal("sticker")

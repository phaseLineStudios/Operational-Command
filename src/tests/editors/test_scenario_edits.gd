extends GdUnitTestSuite

var _data: ScenarioData
var _unit: UnitData


func before_test() -> void:
	_data = ScenarioData.new()
	_unit = Content.unit("us_acr_scout_plt_1983")


func _two_units_with_tasks() -> void:
	ScenarioEdits.add_unit(_data, _unit, Stance.Side.FRIEND, Vector2(10, 10))
	ScenarioEdits.add_unit(_data, _unit, Stance.Side.FRIEND, Vector2(20, 20))
	ScenarioEdits.add_task(_data, MoveTask.new(), 0)  # 0
	ScenarioEdits.add_task(_data, WaitTask.new(), 1)  # 1
	ScenarioEdits.add_task(_data, MoveTask.new(), 0)  # 2
	ScenarioEdits.add_task(_data, MoveTask.new(), 1)  # 3
	ScenarioEdits.add_trigger(_data, Vector2(5, 5))


func test_callsigns_and_ids_count_up() -> void:
	ScenarioEdits.add_unit(_data, _unit, Stance.Side.FRIEND, Vector2.ZERO)
	ScenarioEdits.add_slot(_data, Vector2.ZERO)
	ScenarioEdits.add_unit(_data, _unit, Stance.Side.ENEMY, Vector2.ZERO)
	assert_str(_data.units[0].callsign).is_equal("ALPHA")
	assert_str(_data.deployment.slots[0].callsign).is_equal("BRAVO")
	assert_str(_data.units[1].callsign).is_equal("VICTOR")
	assert_str(_data.units[1].id).is_equal("us_acr_scout_plt_1983_2")
	assert_str(_data.deployment.slots[0].key).is_equal("SLOT_1")


func test_tasks_chain_per_unit_and_insert_after() -> void:
	_two_units_with_tasks()
	assert_array(ScenarioEdits.unit_chain(_data, 0)).is_equal([0, 2])
	assert_array(ScenarioEdits.unit_chain(_data, 1)).is_equal([1, 3])
	ScenarioEdits.add_task(_data, WaitTask.new(), 0, 0)  # 4, between 0 and 2
	assert_array(ScenarioEdits.unit_chain(_data, 0)).is_equal([0, 4, 2])


func test_deleting_a_unit_repairs_every_index() -> void:
	_two_units_with_tasks()
	ScenarioEdits.link(
		_data,
		ScenarioPick.new(ScenarioPick.Kind.TRIGGER, 0),
		ScenarioPick.new(ScenarioPick.Kind.UNIT, 1)
	)
	ScenarioEdits.link(
		_data,
		ScenarioPick.new(ScenarioPick.Kind.TASK, 3),
		ScenarioPick.new(ScenarioPick.Kind.TRIGGER, 0)
	)
	ScenarioEdits.delete(_data, ScenarioPick.new(ScenarioPick.Kind.UNIT, 0))
	assert_int(_data.units.size()).is_equal(1)
	assert_int(_data.tasks.size()).is_equal(2)
	(
		assert_array(_data.tasks.map(func(t: ScenarioTask) -> int: return t.unit_index))
		. is_equal([0, 0])
	)
	assert_array(ScenarioEdits.unit_chain(_data, 0)).is_equal([0, 1])
	assert_array(_data.triggers[0].synced_units).is_equal([0])
	assert_array(_data.triggers[0].synced_tasks).is_equal([1])


func test_deleting_a_task_joins_the_chain() -> void:
	_two_units_with_tasks()
	ScenarioEdits.add_task(_data, WaitTask.new(), 0)  # 4: chain 0 -> 2 -> 4
	ScenarioEdits.delete(_data, ScenarioPick.new(ScenarioPick.Kind.TASK, 2))
	assert_array(ScenarioEdits.unit_chain(_data, 0)).is_equal([0, 3])
	assert_array(ScenarioEdits.unit_chain(_data, 1)).is_equal([1, 2])


func test_only_a_trigger_links() -> void:
	_two_units_with_tasks()
	var unit := ScenarioPick.new(ScenarioPick.Kind.UNIT, 0)
	(
		assert_bool(ScenarioEdits.link(_data, unit, ScenarioPick.new(ScenarioPick.Kind.TASK, 0)))
		. is_false()
	)
	var trig := ScenarioPick.new(ScenarioPick.Kind.TRIGGER, 0)
	assert_bool(ScenarioEdits.link(_data, unit, trig)).is_true()
	assert_bool(ScenarioEdits.link(_data, unit, trig)).is_false()


func test_snapshot_and_restore_undo_everything() -> void:
	_two_units_with_tasks()
	var before := ScenarioEdits.snapshot(_data)
	ScenarioEdits.delete(_data, ScenarioPick.new(ScenarioPick.Kind.UNIT, 0))
	ScenarioEdits.move(_data, ScenarioPick.new(ScenarioPick.Kind.TRIGGER, 0), Vector2(99, 99))
	ScenarioEdits.restore(_data, before)
	assert_int(_data.units.size()).is_equal(2)
	assert_int(_data.tasks.size()).is_equal(4)
	assert_object(_data.tasks[1]).is_instanceof(WaitTask)
	assert_vector(_data.triggers[0].center_m).is_equal(Vector2(5, 5))


func test_slots_link_to_triggers_and_links_clear() -> void:
	_two_units_with_tasks()
	for i in 2:
		ScenarioEdits.add_slot(_data, Vector2(30, 30))
	var trig := ScenarioPick.new(ScenarioPick.Kind.TRIGGER, 0)
	var second_slot := ScenarioPick.new(ScenarioPick.Kind.SLOT, 1)
	assert_bool(ScenarioEdits.has_links(_data, trig)).is_false()
	assert_bool(ScenarioEdits.link(_data, second_slot, trig)).is_true()
	ScenarioEdits.delete(_data, ScenarioPick.new(ScenarioPick.Kind.SLOT, 0))
	assert_array(_data.triggers[0].synced_slots).is_equal([0])
	var copy := ScenarioData.from_dict(DictReader.new(_data.to_dict()))
	assert_array(copy.triggers[0].synced_slots).is_equal([0])
	ScenarioEdits.link(_data, ScenarioPick.new(ScenarioPick.Kind.UNIT, 1), trig)
	assert_bool(ScenarioEdits.has_links(_data, trig)).is_true()
	ScenarioEdits.clear_links(_data, trig)
	assert_bool(ScenarioEdits.has_links(_data, trig)).is_false()

extends GdUnitTestSuite

const EDITOR := preload("res://editors/scenario/scenario_editor.tscn")

var _editor: ScenarioEditor
var _data: ScenarioData


func before_test() -> void:
	_editor = auto_free(EDITOR.instantiate())
	add_child(_editor)
	await get_tree().process_frame
	_data = ScenarioData.new()
	_data.terrain_id = "fulda_gap"
	_editor.shell.open_document(EditorDocument.new("scenarios", _data))


func _windows() -> Array[OCMenuWindow]:
	var out: Array[OCMenuWindow] = []
	for c in _editor.get_children():
		if c is OCMenuWindow and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _form() -> PropertyForm:
	return _windows()[-1].find_children("*", "PropertyForm", true, false)[0] as PropertyForm


func test_the_form_edits_every_kind_of_field() -> void:
	var u := PlacedUnit.new()
	u.callsign = "ALPHA"
	var form: PropertyForm = auto_free(PropertyForm.new())
	form.build(u, ["callsign", "side", "playable", "position_m", "control"])
	var line := form.get_child(1) as LineEdit
	line.text = "BRAVO"
	(form.get_child(3) as OptionButton).select(1)
	(form.get_child(5) as CheckBox).button_pressed = true
	(form.get_child(9) as OptionButton).select(2)
	form.apply(u)
	assert_str(u.callsign).is_equal("BRAVO")
	assert_int(u.side).is_equal(Stance.Side.ENEMY)
	assert_bool(u.playable).is_true()
	assert_int(u.control).is_equal(PlacedUnit.RunBy.COMMANDER)
	var slot := UnitSlot.new()
	form.build(slot, ["allowed_roles"])
	await get_tree().process_frame
	(form.get_child(1) as LineEdit).text = "INF, ARMOR"
	form.apply(slot)
	assert_array(slot.allowed_roles).is_equal(["INF", "ARMOR"])


func test_renaming_a_trigger_keeps_its_commands() -> void:
	_editor.place_trigger(Vector2(100, 100))
	var cmd := CustomCommand.new()
	cmd.keyword = "smoke"
	cmd.trigger_id = "TRG_1"
	_data.custom_commands.append(cmd)
	_editor.dialogs.configure(ScenarioPick.new(ScenarioPick.Kind.TRIGGER, 0))
	(_form().get_child(1) as LineEdit).text = "SMOKE_GO"
	_windows()[-1].ok_pressed.emit()
	assert_str(_data.triggers[0].id).is_equal("SMOKE_GO")
	assert_str(_data.custom_commands[0].trigger_id).is_equal("SMOKE_GO")
	_editor.doc.history.undo()
	assert_str(_data.triggers[0].id).is_equal("TRG_1")


func test_briefing_objectives_are_one_undo_step() -> void:
	_editor.dialogs.briefing()
	var field := (
		_windows()[-1].find_children("*", "ResourceListField", true, false)[0] as ResourceListField
	)
	var o := Objective.new()
	o.id = "take_hill"
	field.items.append(o)
	_windows()[-1].ok_pressed.emit()
	assert_str(_data.briefing.objectives[0].id).is_equal("take_hill")
	_editor.doc.history.undo()
	assert_object(_data.briefing).is_null()


func test_script_problems_are_found_in_the_editor() -> void:
	_editor.place_trigger(Vector2(100, 100))
	_data.triggers[0].on_activate_expr = 'complete_objective("nope")'
	assert_array(Array(ScenarioDialogs.script_problems(_data))).has_size(1)
	_data.triggers[0].on_activate_expr = 'radio("hello")'
	assert_array(Array(ScenarioDialogs.script_problems(_data))).is_empty()


func test_areas_and_minefields_are_placed_dragged_and_deleted() -> void:
	_editor.place_area(Stance.Side.ENEMY, IntentArea.Kind.HOLD, Vector2(500, 500))
	_editor.place_area(Stance.Side.ENEMY, IntentArea.Kind.TAKE, Vector2(900, 500))
	_editor.place_minefield(Stance.Side.ENEMY, Vector2(300, 300))
	assert_int(_data.commanders.size()).is_equal(1)
	var area := ScenarioPick.new(ScenarioPick.Kind.AREA, 1)
	ScenarioEdits.move(_data, area, Vector2(950, 550))
	assert_vector(_data.commanders[0].areas[1].center_m).is_equal(Vector2(950, 550))
	_editor.delete(ScenarioPick.new(ScenarioPick.Kind.AREA, 0))
	_editor.delete(ScenarioPick.new(ScenarioPick.Kind.MINEFIELD, 0))
	assert_int(_data.commanders[0].areas.size()).is_equal(1)
	assert_array(_data.minefields).is_empty()


func test_weather_rejects_a_bad_start_time() -> void:
	assert_bool(ScenarioDialogs.valid_time("1983-06-21T05:30:00")).is_true()
	assert_bool(ScenarioDialogs.valid_time("21/06/1983")).is_false()


func test_playtest_plays_a_copy_and_comes_back_to_the_same_document() -> void:
	_editor.place_slot(Vector2(100, 100))
	Session.scenario_document = _editor.doc
	var copy := ScenarioData.from_dict(DictReader.new(_data.to_dict()))
	assert_int(copy.deployment.slots.size()).is_equal(1)
	var back: ScenarioEditor = auto_free(EDITOR.instantiate())
	add_child(back)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_object(back.doc).is_same(_editor.doc)
	assert_object(Session.scenario_document).is_null()
	assert_array(back.doc.past()).is_equal(["Place slot"])


func test_date_field_round_trips_and_has_no_31st_of_february() -> void:
	var field: DateTimeField = auto_free(DateTimeField.new())
	field.set_text("1983-06-21T05:30:00")
	assert_str(field.text()).is_equal("1983-06-21T05:30:00")
	field.set_text("1984-01-31T12:00:00")
	(field.get_child(2) as SpinBox).value = 2  # the month
	assert_str(field.text()).is_equal("1984-02-29T12:00:00")
	assert_bool(ScenarioDialogs.valid_time(field.text())).is_true()


func test_weather_dialog_sets_the_start_and_undoes() -> void:
	_editor.dialogs.weather()
	var start := _windows()[-1].find_children("*", "DateTimeField", true, false)[0] as DateTimeField
	start.set_text("1985-11-02T04:15:00")
	_windows()[-1].ok_pressed.emit()
	assert_str(_data.start_time).is_equal("1985-11-02T04:15:00")
	_editor.doc.history.undo()
	assert_str(_data.start_time).is_equal(ScenarioData.new().start_time)


func test_settings_offer_the_ticked_units() -> void:
	ScenarioSettings.open(_editor)
	var picked := ""
	for c: Node in _windows()[-1].find_children("*", "CheckBox", true, false):
		var check := c as CheckBox
		if check.tooltip_text.begins_with("infantry_plt_1 "):
			check.button_pressed = true
			picked = "infantry_plt_1"
	assert_str(picked).is_not_empty()
	_windows()[-1].ok_pressed.emit()
	assert_array(_data.deployment.recruit_ids).contains(["infantry_plt_1"])

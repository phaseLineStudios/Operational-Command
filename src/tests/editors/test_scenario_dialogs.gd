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
	_data.triggers[0].on_activate_expr = 'objective("nope").complete()'
	assert_array(Array(ScenarioDialogs.script_problems(_data))).has_size(1)
	_data.triggers[0].on_activate_expr = 'radio("hello")'
	assert_array(Array(ScenarioDialogs.script_problems(_data))).is_empty()


func test_script_boxes_mark_mistakes_while_typing_and_open_the_help() -> void:
	_editor.place_trigger(Vector2(100, 100))
	_data.mission_script = "function greet(who) { radio(who) }"
	_editor.dialogs.configure(ScenarioPick.new(ScenarioPick.Kind.TRIGGER, 0))
	var window := _windows()[-1]
	var fields := window.find_children("*", "ScriptField", true, false)
	assert_int(fields.size()).is_equal(3)
	var field := fields[1] as ScriptField
	field.edit.text = 'greet("A")\nnope()'
	var code := field.run_check()
	assert_array(Array(code.problems)).is_equal(["line 2: unknown function 'nope'"])
	assert_object(field.edit.get_line_background_color(1)).is_equal(ScriptField.ERROR_LINE)
	field.edit.text = 'greet("A")'
	assert_array(Array(field.run_check().problems)).is_empty()  # the mission script's function
	var help := field.find_children("*", "Button", true, false)[0] as Button
	help.pressed.emit()
	var helps := _editor.find_children("*", "OCMenuWindow", true, false).filter(
		func(w: Node) -> bool: return (w as OCMenuWindow).window_title == "Scripting Help"
	)
	assert_int(helps.size()).is_equal(1)


func test_the_mission_script_is_edited_with_undo() -> void:
	_editor.dialogs.mission_script()
	var field := _windows()[-1].find_children("*", "ScriptField", true, false)[0] as ScriptField
	field.edit.text = "let kills = 0"
	_windows()[-1].ok_pressed.emit()
	assert_str(_data.mission_script).is_equal("let kills = 0")
	_editor.doc.history.undo()
	assert_str(_data.mission_script).is_empty()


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


func test_settings_save_unit_offer_supplies_and_later_sections() -> void:
	_data.deployment.recruit_ids.assign(["missing_unit"])
	_data.deployment.ammo_pools[Ammo.Type.HEAVY_WEAPONS] = 60  # untouched, must not round
	ScenarioSettings.open(_editor)
	var window := _windows()[-1]
	var offer := window.find_children("*", "UnitOffer", true, false)[0] as UnitOffer
	offer.set_offered("us_acr_scout_plt_1983", true)
	offer.set_offered("missing_unit", false)
	_spin(window, "Small Arms rounds").value = 1200
	_spin(window, FieldTexts.label(_data.deployment, "replacement_pool")).value = 40
	_spin(window, FieldTexts.label(_data.deployment, "unit_points")).value = 777
	_spin(window, FieldTexts.label(_data, "order")).value = 9
	window.ok_pressed.emit()
	assert_array(_data.deployment.recruit_ids).is_equal(["us_acr_scout_plt_1983"])
	assert_int(_data.deployment.ammo_pools.get(Ammo.Type.SMALL_ARMS, 0)).is_equal(1200)
	assert_int(_data.deployment.replacement_pool).is_equal(40)
	assert_int(_data.deployment.ammo_pools.get(Ammo.Type.HEAVY_WEAPONS, 0)).is_equal(60)
	assert_int(_data.deployment.unit_points).is_equal(777)  # a later section
	assert_int(_data.order).is_equal(9)  # the folded Advanced section


# The number box in the row labelled [param text].
func _spin(window: Control, text: String) -> SpinBox:
	for node: Node in window.find_children("*", "Label", true, false):
		var label := node as Label
		if label.text != text:
			continue
		var row := label.get_parent()
		for i in range(label.get_index() + 1, row.get_child_count()):
			var spin := row.get_child(i) as SpinBox
			if spin:
				return spin
	fail("no number box labelled " + text)
	return SpinBox.new()


func test_offer_moves_units_across() -> void:
	var offer: UnitOffer = auto_free(UnitOffer.new())
	offer.setup([])
	var lists := offer.find_children("*", "ItemList", true, false)
	var available := lists[0] as ItemList
	var shown := available.item_count
	assert_int(shown).is_greater(0)
	available.select(0)
	var id: String = available.get_item_metadata(0)
	available.item_activated.emit(0)
	assert_array(offer.offered()).is_equal([id])
	assert_int(available.item_count).is_equal(shown - 1)
	assert_int((lists[1] as ItemList).item_count).is_equal(1)


func test_briefing_has_every_smeac_paragraph() -> void:
	var b := Briefing.new()
	b.attachments = "B Coy attached"
	b.tasks = "1 Plt: seize the bridge"
	b.coordinating = "Report phase lines"
	b.command_signal = "HQ at the farm"
	var back := Briefing.from_dict(DictReader.new(b.to_dict()))
	assert_str(back.attachments + back.tasks + back.coordinating + back.command_signal).is_equal(
		b.attachments + b.tasks + b.coordinating + b.command_signal
	)
	var text := ""
	for page in TableDocuments.briefing_pages(back, null):
		text += "\n".join(page)
	for part: String in ["Attachments", "b. Tasks", "Coordinating", "5. COMMAND & SIGNAL"]:
		assert_str(text).contains(part)


func test_a_new_faction_gets_a_free_id() -> void:
	assert_str(FactionDialog.id_for("Polish Army!")).is_equal("polish_army")
	assert_str(FactionDialog.id_for("US Army")).is_equal("us_army_2")


func test_a_units_voice_is_picked_from_the_list() -> void:
	var u := PlacedUnit.new()
	var form: PropertyForm = auto_free(PropertyForm.new())
	form.build(u, ["voice"])
	var pick := form.get_child(1) as OptionButton
	assert_str(pick.get_item_text(0)).is_equal("Automatic")
	assert_int(pick.item_count).is_equal(RadioVoices.ids().size() + 1)
	pick.select(2)
	form.apply(u)
	assert_str(u.voice).is_equal(RadioVoices.ids()[1])
	assert_str(PlacedUnit.from_dict(DictReader.new(u.to_dict())).voice).is_equal(u.voice)

extends GdUnitTestSuite

const EDITOR := preload("res://editors/unit/unit_editor.tscn")
const DIR := "user://test_unit_editor"


func after_test() -> void:
	Content.save_to = ""
	Content.user_dir = "user://content"
	Content.reload()
	var dir := ProjectSettings.globalize_path(DIR + "/units")
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))


func _editor(unit: UnitData = null) -> UnitEditor:
	var e: UnitEditor = auto_free(EDITOR.instantiate())
	e.start_with(unit)
	add_child(e)
	return e


func test_edits_a_copy_with_undo() -> void:
	var e := _editor(Content.unit("us_acr_scout_plt_1983"))
	await get_tree().process_frame
	assert_object(e.unit()).is_not_same(Content.unit("us_acr_scout_plt_1983"))
	var before := e.unit().morale
	var spin: SpinBox = null
	for form: Node in e.find_children("*", "PropertyForm", true, false):
		for i in form.get_child_count():
			if (form.get_child(i) as Label) and (form.get_child(i) as Label).text == "Morale":
				spin = form.get_child(i + 1) as SpinBox
	spin.value = before - 0.2
	assert_float(e.unit().morale).is_equal_approx(before - 0.2, 0.001)
	assert_bool(e.doc.dirty()).is_true()
	e.doc.history.undo()
	assert_float(e.unit().morale).is_equal(before)


func test_a_new_unit_saves_and_shows_in_content() -> void:
	Content.save_to = DIR
	Content.user_dir = DIR
	var e := _editor()
	await get_tree().process_frame
	e.unit().id = "test_new_unit"
	e.unit().category_id = "us_army"
	assert_int(Content.save("units", e.unit())).is_equal(OK)
	assert_str(Content.unit("test_new_unit").title).is_equal("New Unit")


func test_the_summary_adds_up_vehicles_and_teams() -> void:
	var u := Content.fresh("units", "us_m60a3_tank_plt_1983") as UnitData
	assert_str(UnitEditor.summary(u)).contains("16 soldiers")
	u.vehicles[0].count = 2
	assert_str(UnitEditor.summary(u)).contains("8 soldiers")


func test_a_team_gets_weapons_in_its_own_dialog() -> void:
	var form := PropertyForm.new()
	form.choices["weapon_id"] = PackedStringArray(["m16a1"])
	form.lists["weapons"] = [WeaponMount.new, LibraryEditor.mount_title, ["weapon_id"]]
	var t := UnitTeam.new()
	t.weapons.append(WeaponMount.new("m16a1", 3, 630))
	form.build(t, ["weapons"])
	var list := form.get_child(1) as ResourceListField
	list.items.append(WeaponMount.new("m16a1", 1, 10))
	var out := UnitTeam.new()
	form.apply(out)
	assert_int(out.weapons.size()).is_equal(2)
	assert_int(t.weapons.size()).is_equal(1)
	form.free()


func test_embedded_editor_closes_instead_of_leaving() -> void:
	var e := _editor()
	e.embedded = true
	await get_tree().process_frame
	var closed := [false]
	e.closed.connect(func() -> void: closed[0] = true)
	e.request_exit()
	assert_bool(closed[0]).is_true()

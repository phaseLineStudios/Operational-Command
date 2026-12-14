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
	var e := _editor(Content.unit("infantry_plt_1"))
	await get_tree().process_frame
	assert_object(e.unit()).is_not_same(Content.unit("infantry_plt_1"))
	var before := e.unit().strength
	var form := e.find_children("*", "PropertyForm", true, false)[0] as PropertyForm
	var spin: SpinBox = null
	for i in form.get_child_count():
		if (form.get_child(i) as Label) and (form.get_child(i) as Label).text == "Strength":
			spin = form.get_child(i + 1) as SpinBox
	spin.value = before + 5
	assert_int(e.unit().strength).is_equal(before + 5)
	assert_bool(e.doc.dirty()).is_true()
	e.doc.history.undo()
	assert_int(e.unit().strength).is_equal(before)


func test_a_new_unit_saves_and_shows_in_content() -> void:
	Content.save_to = DIR
	Content.user_dir = DIR
	var e := _editor()
	await get_tree().process_frame
	e.unit().id = "test_new_unit"
	e.unit().category_id = "us_army"
	assert_int(Content.save("units", e.unit())).is_equal(OK)
	assert_str(Content.unit("test_new_unit").title).is_equal("New Unit")


func test_attack_preview_follows_weapons() -> void:
	var u := UnitData.new()
	u.strength = 10
	u.morale = 1.0
	var bare := CombatSystem.fresh_attack(u, Content.ammo_damage())
	var gun := EquipmentItem.new()
	gun.category = EquipmentItem.Category.WEAPON
	gun.ammo = Ammo.Type.TANK_GUN
	u.equipment.append(gun)
	assert_float(CombatSystem.fresh_attack(u, Content.ammo_damage())).is_greater(bare)


func test_embedded_editor_closes_instead_of_leaving() -> void:
	var e := _editor()
	e.embedded = true
	await get_tree().process_frame
	var closed := [false]
	e.closed.connect(func() -> void: closed[0] = true)
	e.request_exit()
	assert_bool(closed[0]).is_true()

extends GdUnitTestSuite
## The vehicle and weapon editors: edits with undo, weapons fitted from the weapon library,
## saving into content.

const VEHICLES := preload("res://editors/library/vehicle_editor.tscn")
const WEAPONS := preload("res://editors/library/weapon_editor.tscn")
const DIR := "user://test_library_editor"


func before_test() -> void:
	Content.save_to = DIR
	Content.user_dir = DIR
	Content.reload()


func after_test() -> void:
	for kind: String in ["vehicles", "weapons"]:
		var dir := ProjectSettings.globalize_path(DIR + "/" + kind)
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
	Content.save_to = ""
	Content.user_dir = "user://content"
	Content.reload()


func _spin(e: Control, label: String) -> SpinBox:
	for form: Node in e.find_children("*", "PropertyForm", true, false):
		for i in form.get_child_count():
			if (form.get_child(i) as Label) and (form.get_child(i) as Label).text == label:
				return form.get_child(i + 1) as SpinBox
	return null


func test_a_weapon_edits_with_undo_and_saves() -> void:
	var e: LibraryEditor = auto_free(WEAPONS.instantiate())
	add_child(e)
	await get_tree().process_frame
	var w := e.doc.resource as WeaponData
	_spin(e, "Penetration (mm)").value = 350
	assert_float(w.penetration_mm).is_equal(350.0)
	e.doc.history.undo()
	assert_float(w.penetration_mm).is_equal(0.0)
	w.id = "test_gun"
	assert_int(Content.save("weapons", w)).is_equal(OK)
	assert_str(Content.weapon("test_gun").title).is_equal("New Weapon")


func test_a_vehicle_is_fitted_with_a_library_weapon() -> void:
	var gun := WeaponData.new()
	gun.id = "test_gun"
	gun.title = "Test Gun"
	assert_int(Content.save("weapons", gun)).is_equal(OK)
	var e: LibraryEditor = auto_free(VEHICLES.instantiate())
	add_child(e)
	await get_tree().process_frame
	var lists := e.find_children("*", "ResourceListField", true, false)
	var crew_list := lists[0] as ResourceListField  # in the Crew section, above Weapons
	var list := lists[1] as ResourceListField
	assert_array(Array(list.choices["weapon_id"])).contains(["test_gun"])
	list.items.append(WeaponMount.new("test_gun", 2, 100))
	list.changed.emit()
	var v := e.doc.resource as VehicleData
	assert_int(v.weapons.size()).is_equal(1)
	assert_str(LibraryEditor.summary(v)).contains("2x Test Gun, 100 rounds")
	e.doc.history.undo()
	assert_int(v.weapons.size()).is_equal(0)
	crew_list.items.append(WeaponMount.new("test_gun", 3, 90))
	crew_list.changed.emit()
	v = e.doc.resource as VehicleData
	assert_int(v.crew_weapons.size()).is_equal(1)
	assert_str(LibraryEditor.summary(v)).contains("Crew: 3x Test Gun, 90 rounds")


func test_a_weapon_picked_from_an_empty_library_stays_unset() -> void:
	var form := PropertyForm.new()
	form.choices["weapon_id"] = PackedStringArray()
	form.build(WeaponMount.new(), ["weapon_id"])
	assert_str(str(form.value("weapon_id"))).is_equal("")
	form.free()


func test_embedded_editor_closes_instead_of_leaving() -> void:
	var e: LibraryEditor = auto_free(VEHICLES.instantiate())
	e.embedded = true
	add_child(e)
	await get_tree().process_frame
	var closed := [false]
	e.closed.connect(func() -> void: closed[0] = true)
	e.request_exit()
	assert_bool(closed[0]).is_true()

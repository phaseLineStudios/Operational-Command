extends GdUnitTestSuite
## The settings screen: rows from the settings list, presets, Apply, and the prompts on Back and
## after a display change.

const PATH := "user://test_settings_menu.cfg"

var _menu: SettingsMenu


func before_test() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	_menu = (load("res://ui/menus/settings_menu.tscn") as PackedScene).instantiate()
	_menu.path = PATH
	add_child(_menu)


func after_test() -> void:
	_menu.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	get_tree().call_group(SettingsFile.GROUP, &"apply_settings", SettingsFile.open())
	InputMap.load_from_project_settings()


func test_every_setting_gets_a_row() -> void:
	for d in SettingsFile.defs():
		var id: String = d["id"]
		assert_object(_menu.row(id)).is_not_null()


func test_a_preset_sets_its_options_and_a_change_makes_it_custom() -> void:
	var quality := _menu.row("video/quality")
	quality.value = 0
	quality.changed.emit(quality)
	assert_bool(_menu.row("video/ssao").value).is_false()
	assert_int(_menu.row("video/shadows").value).is_equal(0)
	var ssao := _menu.row("video/ssao")
	ssao.value = true
	ssao.changed.emit(ssao)
	assert_int(quality.value).is_equal(3)


func test_apply_saves_and_back_asks_about_unsaved_changes() -> void:
	var vsync := _menu.row("video/vsync")
	vsync.value = false
	vsync.changed.emit(vsync)
	assert_bool(_menu.is_dirty()).is_true()
	_menu.apply()
	assert_bool(SettingsFile.value(SettingsFile.open(PATH), "video/vsync")).is_false()
	assert_bool(_menu.is_dirty()).is_false()
	var fps := _menu.row("video/show_fps")
	fps.value = true
	fps.changed.emit(fps)
	(_menu.get_node("%Back") as Button).pressed.emit()
	assert_bool((_menu.get_node("%Confirm") as Control).visible).is_true()


func test_a_display_change_reverts_unless_kept() -> void:
	var scale := _menu.row("video/ui_scale")
	scale.value = 1.25
	scale.changed.emit(scale)
	_menu.apply()
	var confirm: OCMenuConfirmation = _menu.get_node("%Confirm")
	assert_bool(confirm.visible).is_true()
	confirm.cancel_pressed.emit()
	assert_float(SettingsFile.value(SettingsFile.open(PATH), "video/ui_scale")).is_equal(1.0)
	assert_float(scale.value).is_equal(1.0)

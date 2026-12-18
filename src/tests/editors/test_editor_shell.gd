extends GdUnitTestSuite

const DIR := "user://test_editor_shell"

var _shells: Array[EditorShell] = []


func before_test() -> void:
	Content.save_to = DIR


func after_test() -> void:
	for s in _shells:
		s.queue_free()
	_shells.clear()
	Content.save_to = ""
	Content.reload()
	var dir := ProjectSettings.globalize_path(DIR + "/units")
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))


func _shell(unit_id: String, from_file: bool) -> EditorShell:
	var shell := EditorShell.new()
	shell.kind = "units"
	shell.noun = "unit"
	add_child(shell)
	_shells.append(shell)
	var u := Content.fresh("units", "us_acr_scout_plt_1983") as UnitData
	u.id = unit_id
	shell.open_document(EditorDocument.new("units", u, from_file))
	return shell


func test_save_as_asks_before_replacing_an_existing_file() -> void:
	var shell := _shell("", false)
	var path := DIR + "/units/us_acr_scout_plt_1983.json"
	shell._name.text = "us_acr_scout_plt_1983"
	shell._save_named()
	assert_bool(FileAccess.file_exists(path)).is_false()
	assert_bool(shell._replace.visible).is_true()
	shell._replace.ok_pressed.emit()
	assert_bool(FileAccess.file_exists(path)).is_true()
	assert_bool(shell.document.dirty()).is_false()


func test_closing_the_window_asks_for_every_open_editor() -> void:
	var outer := _shell("us_acr_scout_plt_1983", true)
	var inner := _shell("us_acr_scout_plt_1983", true)
	outer.document.act("Change", func() -> void: pass, func() -> void: pass)
	# Every node hears the close request; only the newest shell acts, for all of them.
	inner.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	outer.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_bool(outer._ask.visible).is_true()
	assert_bool(inner._ask.visible).is_false()

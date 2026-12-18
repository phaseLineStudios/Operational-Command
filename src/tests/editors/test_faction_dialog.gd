extends GdUnitTestSuite

const DIR := "user://test_faction_dialog"

var _host: Control


func before_test() -> void:
	Content.save_to = DIR
	_host = auto_free(Control.new())
	add_child(_host)


func after_test() -> void:
	Content.save_to = ""
	Content.reload()
	var dir := ProjectSettings.globalize_path(DIR + "/unit_categories")
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))


func test_only_unused_factions_are_deleted() -> void:
	for id: String in ["spare", "open_units"]:
		var c := UnitCategory.new()
		c.id = id
		c.title = id
		Content.save("unit_categories", c)
	var saved := [false]
	FactionDialog.open(_host, func() -> void: saved[0] = true, "open_units")
	var list := _host.find_children("*", "ResourceListField", true, false)[0] as ResourceListField
	list.items.clear()  # the author deleted every faction
	var window := _host.find_children("*", "OCMenuWindow", true, false)[-1] as OCMenuWindow
	window.ok_pressed.emit()
	assert_bool(saved[0]).is_true()
	var ids := Content.ids("unit_categories")
	assert_bool(ids.has("spare")).is_false()
	assert_bool(ids.has("open_units")).is_true()  # the open unit's, not saved yet
	assert_bool(ids.has("us_army")).is_true()  # units use it

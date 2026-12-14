extends GdUnitTestSuite
## Saves on disk.

const DIR := "user://test_saves"

var store := SaveStore.new(DIR)


func after_test() -> void:
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR.path_join(f)))


func test_create_list_read_and_delete() -> void:
	var a := store.create("camp", "First")
	var b := store.create("camp")
	store.create("other")
	a.completed_missions.append("one")
	a.unit_states["tanks"] = UnitState.new()
	a.last_played_timestamp = 0
	store.write(a)
	var listed := store.list("camp")
	assert_int(listed.size()).is_equal(2)
	var back := store.read(a.save_id)
	assert_str(back.save_name).is_equal("First")
	assert_array(back.completed_missions).is_equal(["one"])
	assert_bool(back.unit_states.has("tanks")).is_true()
	assert_bool(b.save_name.begins_with("Save ")).is_true()
	assert_bool(store.delete(a.save_id)).is_true()
	assert_int(store.list("camp").size()).is_equal(1)
	assert_object(store.read(a.save_id)).is_null()
	assert_object(store.last("camp")).is_not_null()
	assert_object(store.last("nobody")).is_null()

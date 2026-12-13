extends GdUnitTestSuite


static func _v0_to_v1(d: Dictionary) -> Dictionary:
	d["name"] = d.get("title", "")
	d.erase("title")
	return d


static func _v1_to_v2(d: Dictionary) -> Dictionary:
	var strength: float = d.get("strength", 100)
	d["strength"] = strength / 100.0
	return d


func _migrator() -> SchemaMigrator:
	return SchemaMigrator.new("unit", [_v0_to_v1, _v1_to_v2])


func test_unversioned_data_runs_all_steps() -> void:
	var result := _migrator().migrate({"title": "Alpha", "strength": 50})
	assert_bool(result.ok).is_true()
	assert_dict(result.data).is_equal({"name": "Alpha", "strength": 0.5, "schema_version": 2})


func test_partially_migrated_data_runs_remaining_steps() -> void:
	var result := _migrator().migrate({"name": "Bravo", "strength": 80, "schema_version": 1})
	assert_dict(result.data).is_equal({"name": "Bravo", "strength": 0.8, "schema_version": 2})


func test_current_data_is_unchanged() -> void:
	var data := {"name": "Charlie", "strength": 1.0, "schema_version": 2}
	assert_dict(_migrator().migrate(data).data).is_equal(data)


func test_input_is_not_modified() -> void:
	var data := {"title": "Delta", "strength": 50}
	_migrator().migrate(data)
	assert_dict(data).is_equal({"title": "Delta", "strength": 50})


func test_newer_version_is_rejected() -> void:
	var result := _migrator().migrate({"schema_version": 3})
	assert_bool(result.ok).is_false()
	assert_str(result.error).contains("supports up to 2")


func test_step_returning_non_dictionary_fails() -> void:
	var broken := SchemaMigrator.new("unit", [func(_d: Dictionary) -> Variant: return null])
	var result := broken.migrate({})
	assert_bool(result.ok).is_false()
	assert_str(result.error).contains("step 0 -> 1")


func test_no_steps_means_version_zero() -> void:
	var result := SchemaMigrator.new("empty", []).migrate({"a": 1})
	assert_dict(result.data).is_equal({"a": 1, "schema_version": 0})

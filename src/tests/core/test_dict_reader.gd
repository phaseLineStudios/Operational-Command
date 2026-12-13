extends GdUnitTestSuite


func test_missing_keys_give_defaults_without_issues() -> void:
	var r := DictReader.new({})
	assert_str(r.string("a", "x")).is_equal("x")
	assert_int(r.integer("a", 3)).is_equal(3)
	assert_bool(r.boolean("a", true)).is_true()
	assert_array(r.issues).is_empty()


func test_whole_floats_read_as_integers() -> void:
	var r := DictReader.new({"n": 36.0, "f": 1.5})
	assert_int(r.integer("n")).is_equal(36)
	assert_int(r.integer("f", 7)).is_equal(7)
	assert_array(r.issues).has_size(1)


func test_wrong_types_are_reported_with_path() -> void:
	var r := DictReader.new({"stats": {"attack": "high"}}, "unit.json")
	assert_float(r.child("stats").number("attack", 25.0)).is_equal(25.0)
	assert_array(r.issues).contains_exactly(["unit.json.stats.attack: expected number, got String"])


func test_vectors_accept_object_and_array_forms() -> void:
	var r := DictReader.new({"a": {"x": 1, "y": 2.5}, "b": [3, 4], "c": "nope"})
	assert_vector(r.vec2("a")).is_equal(Vector2(1, 2.5))
	assert_vector(r.vec2("b")).is_equal(Vector2(3, 4))
	assert_vector(r.vec2("c", Vector2.ONE)).is_equal(Vector2.ONE)
	assert_array(r.issues).has_size(1)


func test_enums_read_by_name_or_legacy_index() -> void:
	var names := ["LOW", "HIGH"]
	var r := DictReader.new({"a": "HIGH", "b": 1, "c": 9})
	assert_int(r.enum_index("a", names, 0)).is_equal(1)
	assert_int(r.enum_index("b", names, 0)).is_equal(1)
	assert_int(r.enum_index("c", names, 0)).is_equal(0)
	assert_array(r.issues).has_size(1)


func test_children_share_issues_and_keep_positions() -> void:
	var r := DictReader.new({"items": [5, {"n": "x"}]})
	var items := r.children("items")
	assert_array(items).has_size(2)
	assert_bool(items[0].has("n")).is_false()
	assert_str(items[1].string("n")).is_equal("x")
	items[1].integer("n")
	assert_array(r.issues).has_size(2)

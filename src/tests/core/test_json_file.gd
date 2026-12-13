extends GdUnitTestSuite

var _dir: String


func before_test() -> void:
	_dir = create_temp_dir("json_file")


func test_write_then_read_round_trips() -> void:
	var path := _dir + "/a.json"
	var data := {"name": "Alpha", "strength": 42.0, "tags": ["inf", "recon"], "nested": {"x": 1.0}}
	assert_int(JsonFile.write(path, data)).is_equal(OK)
	var result := JsonFile.read(path)
	assert_bool(result.ok).is_true()
	assert_dict(result.data).is_equal(data)


func test_write_overwrites_existing_file() -> void:
	var path := _dir + "/b.json"
	assert_int(JsonFile.write(path, {"v": 1.0})).is_equal(OK)
	assert_int(JsonFile.write(path, {"v": 2.0})).is_equal(OK)
	assert_dict(JsonFile.read(path).data).is_equal({"v": 2.0})
	assert_bool(FileAccess.file_exists(path + ".tmp")).is_false()


func test_write_creates_missing_directories() -> void:
	var path := _dir + "/deep/er/c.json"
	assert_int(JsonFile.write(path, {})).is_equal(OK)
	assert_bool(FileAccess.file_exists(path)).is_true()


func test_read_missing_file_fails() -> void:
	var result := JsonFile.read(_dir + "/missing.json")
	assert_bool(result.ok).is_false()
	assert_str(result.error).contains("not found")


func test_read_invalid_json_fails_with_line() -> void:
	var path := _dir + "/bad.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{\n "a": 1,\n oops\n}')
	f.close()
	var result := JsonFile.read(path)
	assert_bool(result.ok).is_false()
	assert_str(result.error).contains("line")


func test_read_non_object_fails() -> void:
	var path := _dir + "/array.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("[1, 2, 3]")
	f.close()
	var result := JsonFile.read(path)
	assert_bool(result.ok).is_false()
	assert_str(result.error).contains("not a JSON object")

extends GdUnitTestSuite
## Key bindings saved in the settings file.


func after_test() -> void:
	InputMap.load_from_project_settings()


func test_bindings_round_trip_and_reset() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_T
	InputMap.action_erase_events(&"ptt")
	InputMap.action_add_event(&"ptt", key)
	var cfg := ConfigFile.new()
	SettingsFile.store_bindings(cfg)
	InputMap.load_from_project_settings()
	assert_bool(InputMap.action_has_event(&"ptt", key)).is_false()
	SettingsFile.apply_bindings(cfg)
	assert_bool(InputMap.action_has_event(&"ptt", key)).is_true()
	SettingsFile.reset_bindings(cfg)
	assert_bool(cfg.has_section("controls")).is_false()
	assert_bool(InputMap.action_has_event(&"ptt", key)).is_false()


func test_old_settings_move_to_their_new_keys() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "crt_effect", false)
	cfg.set_value("video", "res_index", 1)
	SettingsFile.upgrade(cfg)
	assert_float(SettingsFile.value(cfg, "video/crt_strength")).is_equal(0.0)
	assert_str(SettingsFile.value(cfg, "video/resolution")).is_equal("1600x900")
	assert_bool(cfg.has_section_key("video", "res_index")).is_false()
	assert_bool(cfg.has_section_key("video", "crt_effect")).is_false()


func test_a_missing_setting_reads_as_its_default() -> void:
	var cfg := ConfigFile.new()
	assert_bool(SettingsFile.value(cfg, "video/vsync")).is_true()
	assert_int(SettingsFile.value(cfg, "video/quality")).is_equal(2)
	assert_int(SettingsFile.value(cfg, "video/fps_cap")).is_equal(0)
	assert_float(SettingsFile.value(cfg, "video/ui_scale")).is_equal(1.0)


func test_every_setting_has_a_category_and_help() -> void:
	for d in SettingsFile.defs():
		assert_array(SettingsFile.categories()).contains([d["category"]])
		assert_str(str(d.get("help", ""))).is_not_empty()
	assert_array(SettingsFile.rebindable()).contains([&"ptt", &"move_forward"])

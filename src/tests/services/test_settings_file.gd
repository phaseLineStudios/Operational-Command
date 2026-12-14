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

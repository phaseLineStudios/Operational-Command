class_name SettingsFile
extends RefCounted
## The player's settings in user://settings.cfg: video, audio and key bindings. Services read
## their section at start; the settings menu writes them.

const PATH := "user://settings.cfg"
## Actions the player may rebind.
const REBINDABLE: Array[StringName] = [&"ptt", &"radio_type", &"pause_menu"]


## The settings file (empty when there is none yet).
static func open(path := PATH) -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(path)
	return cfg


## Put the saved bindings of [constant REBINDABLE] actions in the input map; actions with none
## saved keep the project's defaults.
static func apply_bindings(cfg: ConfigFile) -> void:
	for action in REBINDABLE:
		if not InputMap.has_action(action) or not cfg.has_section_key("controls", action):
			continue
		var events: Array = cfg.get_value("controls", action, [])
		InputMap.action_erase_events(action)
		for e: Variant in events:
			if e is InputEvent:
				InputMap.action_add_event(action, e as InputEvent)


## Store the current bindings of [constant REBINDABLE] actions in [param cfg].
static func store_bindings(cfg: ConfigFile) -> void:
	for action in REBINDABLE:
		if InputMap.has_action(action):
			cfg.set_value("controls", action, InputMap.action_get_events(action))


## Forget the saved bindings and go back to the project's.
static func reset_bindings(cfg: ConfigFile) -> void:
	if cfg.has_section("controls"):
		cfg.erase_section("controls")
	InputMap.load_from_project_settings()

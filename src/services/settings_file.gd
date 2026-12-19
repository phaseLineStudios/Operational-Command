class_name SettingsFile
extends RefCounted
## The player's settings in user://settings.cfg, and what each setting is: [constant SCHEMA]
## lists them (id [code]section/key[/code], category, control type, label, help, default) in the
## order the settings screen shows them. Read a setting with [method value]; the settings screen
## writes the file, then calls [code]apply_settings(cfg)[/code] on the nodes in [constant GROUP].

const PATH := "user://settings.cfg"
## What every setting is.
const SCHEMA := "res://services/settings_schema.json"
## Nodes that put settings into effect join this group and have [code]apply_settings(cfg)[/code].
const GROUP := &"settings_listener"
## The [code]res_index[/code] the first settings stored a resolution as.
const OLD_RESOLUTIONS: Array[String] = ["1920x1080", "1600x900", "1366x768", "1280x720"]

static var _defs: Array[Dictionary] = []
static var _categories: Array[String] = []
static var _by_id: Dictionary[String, Dictionary] = {}


## The settings file (empty when there is none yet), with settings from older versions upgraded.
static func open(path := PATH) -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(path)
	upgrade(cfg)
	return cfg


## Every setting, in screen order.
static func defs() -> Array[Dictionary]:
	_load()
	return _defs


## The settings screen's categories, in order.
static func categories() -> Array[String]:
	_load()
	return _categories


## The setting with [param id], or an empty dictionary.
static func def(id: String) -> Dictionary:
	_load()
	return _by_id.get(id, {})


## The value of setting [param id] in [param cfg], or its default.
static func value(cfg: ConfigFile, id: String) -> Variant:
	return cfg.get_value(id.get_slice("/", 0), id.get_slice("/", 1), def(id).get("default"))


## Store [param v] as setting [param id] in [param cfg].
static func store(cfg: ConfigFile, id: String, v: Variant) -> void:
	cfg.set_value(id.get_slice("/", 0), id.get_slice("/", 1), v)


## Actions the player may rebind: the [code]binding[/code] settings.
static func rebindable() -> Array[StringName]:
	var out: Array[StringName] = []
	for d in defs():
		if d["type"] == "binding":
			out.append(StringName(str(d["id"]).get_slice("/", 1)))
	return out


## Move settings stored by older versions to their current keys.
static func upgrade(cfg: ConfigFile) -> void:
	if cfg.has_section_key("video", "crt_effect"):
		var on: bool = cfg.get_value("video", "crt_effect")
		if not on and not cfg.has_section_key("video", "crt_strength"):
			cfg.set_value("video", "crt_strength", 0.0)
		cfg.erase_section_key("video", "crt_effect")
	if cfg.has_section_key("video", "res_index"):
		var i: int = cfg.get_value("video", "res_index")
		if not cfg.has_section_key("video", "resolution") and i in range(OLD_RESOLUTIONS.size()):
			cfg.set_value("video", "resolution", OLD_RESOLUTIONS[i])
		cfg.erase_section_key("video", "res_index")
	for gone: String in ["ssao", "ssr"]:  # replaced by the baked light
		if cfg.has_section_key("video", gone):
			cfg.erase_section_key("video", gone)


## Put the saved bindings of [method rebindable] actions in the input map; actions with none
## saved keep the project's defaults.
static func apply_bindings(cfg: ConfigFile) -> void:
	for action in rebindable():
		if not InputMap.has_action(action) or not cfg.has_section_key("controls", action):
			continue
		var events: Array = cfg.get_value("controls", action, [])
		InputMap.action_erase_events(action)
		for e: Variant in events:
			if e is InputEvent:
				InputMap.action_add_event(action, e as InputEvent)


## Store the current bindings of [method rebindable] actions in [param cfg].
static func store_bindings(cfg: ConfigFile) -> void:
	for action in rebindable():
		if InputMap.has_action(action):
			cfg.set_value("controls", action, InputMap.action_get_events(action))


## Forget the saved bindings and go back to the project's.
static func reset_bindings(cfg: ConfigFile) -> void:
	if cfg.has_section("controls"):
		cfg.erase_section("controls")
	InputMap.load_from_project_settings()


static func _load() -> void:
	if not _defs.is_empty():
		return
	var read := JsonFile.read(SCHEMA)
	if not read.ok:
		Log.error("settings", read.error)
		return
	var cats: Array = read.data.get("categories", [])
	for c: Variant in cats:
		_categories.append(str(c))
	var rows: Array = read.data.get("settings", [])
	for row: Dictionary in rows:
		var d := row.duplicate()
		# JSON numbers are floats: a choice without values stores its index
		if d["type"] in ["choice", "monitor"] and not d.has("values"):
			var index: float = d["default"]
			d["default"] = roundi(index)
		if d.has("values"):
			var values: Array = d["values"]
			if values.all(func(x: float) -> bool: return x == floorf(x)):
				d["values"] = values.map(func(x: float) -> int: return roundi(x))
				var whole: float = d["default"]
				d["default"] = roundi(whole)
		_defs.append(d)
		_by_id[str(d["id"])] = d

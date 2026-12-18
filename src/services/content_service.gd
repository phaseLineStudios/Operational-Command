class_name ContentService
extends Node
## The game's content (autoload [code]Content[/code]).
##
## Loads JSON content on first use: reads it, migrates it to the current
## schema, builds the typed resource and caches it by id. Problems in a file are
## logged as warnings; a missing or unreadable file gives null and an error.
## Content comes from [member data_dir] (shipped) and [member user_dir] (made by players); when
## both have an id, the one in [method save_dir] wins. Editors write with [method save].

const _CATEGORY := "Content"

## Folder holding one sub-folder per content kind; tests point this elsewhere.
@export_dir var data_dir: String = "res://data"
## Folder of player-made content, one sub-folder per kind like [member data_dir].
@export_dir var user_dir: String = "user://content"
## Folder holding terrain brush resources.
@export_dir var brush_dir: String = "res://assets/terrain_brushes"

## Where [method save] writes; empty picks by build (see [method save_dir]). Tests set it.
var save_to := ""

## Each content kind (its folder under [member data_dir]) -> [its migrator, its builder].
var _kinds: Dictionary[String, Array] = {
	"units": [UnitData.migrator, _unit],
	"vehicles": [VehicleData.migrator, VehicleData.from_dict],
	"weapons": [WeaponData.migrator, WeaponData.from_dict],
	"unit_categories": [UnitCategory.migrator, UnitCategory.from_dict],
	"campaigns": [CampaignData.migrator, CampaignData.from_dict],
	"scenarios": [ScenarioData.migrator, ScenarioData.from_dict],
	"terrains": [TerrainData.migrator, TerrainData.from_dict],
	"voice": [VoiceLines.migrator, VoiceLines.from_dict],
}
var _cache: Dictionary[String, Dictionary] = {}
var _ammo_damage: AmmoDamageTable = preload("res://assets/configs/ammo_damage.tres")
var _terrain_effects: TerrainEffectsConfig = preload("res://assets/configs/terrain_effects.tres")


## The unit template [param id], or null.
func unit(id: String) -> UnitData:
	return _fetch("units", id)


## Unit templates for [param ids], in order; unknown ids are logged and skipped.
func units(ids: Array[String]) -> Array[UnitData]:
	var out: Array[UnitData] = []
	for id in ids:
		var u := unit(id)
		if u:
			out.append(u)
	return out


## Every unit template, sorted by title.
func all_units() -> Array[UnitData]:
	var out: Array[UnitData] = []
	out.assign(_all("units"))
	out.sort_custom(func(a: UnitData, b: UnitData) -> bool: return a.title < b.title)
	return out


## Vehicle and weapon types by id, for [method UnitData.resolve]; unknown ids give null.
func library() -> EquipmentLibrary:
	return EquipmentLibrary.new(
		func(id: String) -> VehicleData: return vehicle(id) if _exists("vehicles", id) else null,
		func(id: String) -> WeaponData: return weapon(id) if _exists("weapons", id) else null
	)


## The vehicle type [param id], or null.
func vehicle(id: String) -> VehicleData:
	return _fetch("vehicles", id)


## Every vehicle type, sorted by title.
func all_vehicles() -> Array[VehicleData]:
	var out: Array[VehicleData] = []
	out.assign(_all("vehicles"))
	out.sort_custom(func(a: VehicleData, b: VehicleData) -> bool: return a.title < b.title)
	return out


## The weapon type [param id], or null.
func weapon(id: String) -> WeaponData:
	return _fetch("weapons", id)


## Every weapon type, sorted by title.
func all_weapons() -> Array[WeaponData]:
	var out: Array[WeaponData] = []
	out.assign(_all("weapons"))
	out.sort_custom(func(a: WeaponData, b: WeaponData) -> bool: return a.title < b.title)
	return out


func unit_category(id: String) -> UnitCategory:
	return _fetch("unit_categories", id)


## Every unit category, sorted by title.
func all_unit_categories() -> Array[UnitCategory]:
	var out: Array[UnitCategory] = []
	out.assign(_all("unit_categories"))
	out.sort_custom(func(a: UnitCategory, b: UnitCategory) -> bool: return a.title < b.title)
	return out


func campaign(id: String) -> CampaignData:
	return _fetch("campaigns", id)


## Every campaign, in campaign-select order.
func all_campaigns() -> Array[CampaignData]:
	var out: Array[CampaignData] = []
	out.assign(_all("campaigns"))
	out.sort_custom(func(a: CampaignData, b: CampaignData) -> bool: return a.order < b.order)
	return out


func scenario(id: String) -> ScenarioData:
	return _fetch("scenarios", id)


## Every scenario, by order then title; the quick-play list.
func all_scenarios() -> Array[ScenarioData]:
	var out: Array[ScenarioData] = []
	out.assign(_all("scenarios"))
	out.sort_custom(
		func(a: ScenarioData, b: ScenarioData) -> bool:
			return a.order < b.order or (a.order == b.order and a.title < b.title)
	)
	return out


## Scenarios of [param c] in campaign order; unknown ids are logged and skipped.
func campaign_scenarios(c: CampaignData) -> Array[ScenarioData]:
	var out: Array[ScenarioData] = []
	for id in c.scenario_ids:
		var s := scenario(id)
		if s:
			out.append(s)
	return out


func terrain(id: String) -> TerrainData:
	return _fetch("terrains", id)


func all_terrains() -> Array[TerrainData]:
	var out: Array[TerrainData] = []
	out.assign(_all("terrains"))
	return out


## The terrain brush [param id] (its file name), or null.
func brush(id: String) -> TerrainBrush:
	var path := "%s/%s.tres" % [brush_dir, id]
	if not ResourceLoader.exists(path):
		Log.error(_CATEGORY, "No terrain brush '%s'" % id)
		return null
	return load(path)


## Every terrain brush, by id.
func all_brushes() -> Dictionary[String, TerrainBrush]:
	var out: Dictionary[String, TerrainBrush] = {}
	for file in ResourceLoader.list_directory(brush_dir):
		if file.get_extension() == "tres":
			out[file.get_basename()] = load("%s/%s" % [brush_dir, file])
	return out


## What units say on the radio, or null if the file is missing.
func voice_lines() -> VoiceLines:
	return _fetch("voice", "voice_lines")


## Damage of each ammunition type.
func ammo_damage() -> AmmoDamageTable:
	return _ammo_damage


## Terrain and weather combat modifiers.
func terrain_effects() -> TerrainEffectsConfig:
	return _terrain_effects


## Drop cached content so the next request reads the files again (after editing).
func reload() -> void:
	_cache.clear()


## Where editors save: the project's [member data_dir] when run from the editor, else
## [member user_dir] (an exported game cannot write res://).
func save_dir() -> String:
	if save_to:
		return save_to
	return data_dir if OS.has_feature("editor") else user_dir


## Ids of every [param kind] content file, sorted.
func ids(kind: String) -> PackedStringArray:
	var out := PackedStringArray()
	for dir: String in [save_dir(), data_dir, user_dir]:  # save_dir: the tests' own folder
		var folder := "%s/%s" % [dir, kind]
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() == "json" and not file.get_basename() in out:
				out.append(file.get_basename())
	out.sort()
	return out


## A copy of [param kind] [param id] read from its file, not shared with the game's cache: for
## an editor to change.
func fresh(kind: String, id: String) -> Resource:
	return _read(kind, id)


## Write [param res] as [param kind] content under its [code]id[/code] into [method save_dir];
## the game reads it from the file again next time.
func save(kind: String, res: Resource) -> Error:
	var id: String = res.get("id")
	var dir := "%s/%s" % [save_dir(), kind]
	DirAccess.make_dir_recursive_absolute(dir)
	var steps: Array = _kinds[kind]
	var migrator: Callable = steps[0]
	var data: Dictionary = res.call("to_dict")
	var schema: SchemaMigrator = migrator.call()
	var err := DataFile.write("%s/%s.json" % [dir, id], schema, data)
	_forget(kind, id)
	if err != OK:
		Log.error(_CATEGORY, "cannot save %s '%s': %s" % [kind, id, error_string(err)])
	return err


## Delete [param kind] [param id] from [method save_dir]; OK when it is gone.
func delete(kind: String, id: String) -> Error:
	_forget(kind, id)
	var path := ProjectSettings.globalize_path("%s/%s/%s.json" % [save_dir(), kind, id])
	return DirAccess.remove_absolute(path)


func _forget(kind: String, id: String) -> void:
	_kind_cache(kind).erase(id)
	if kind in ["vehicles", "weapons"]:
		_cache.erase("units")  # units add up their vehicles and weapons when read


func _unit(r: DictReader) -> UnitData:
	var u := UnitData.from_dict(r)
	u.resolve(library())
	for p in u.problems:
		r.issues.append("%s: %s" % [u.id, p])
	return u


func _exists(kind: String, id: String) -> bool:
	if _kind_cache(kind).has(id):
		return true
	for dir: String in [save_dir(), data_dir, user_dir]:
		if FileAccess.file_exists("%s/%s/%s.json" % [dir, kind, id]):
			return true
	return false


func _fetch(kind: String, id: String) -> Resource:
	var cache := _kind_cache(kind)
	if not cache.has(id):
		cache[id] = _read(kind, id)
	return cache[id]


func _read(kind: String, id: String) -> Resource:
	# The folder editors save to wins, so a save is what opens next (player content in a game).
	var first := save_dir()
	var path := "%s/%s/%s.json" % [first, kind, id]
	if not FileAccess.file_exists(path):
		path = "%s/%s/%s.json" % [user_dir if first == data_dir else data_dir, kind, id]
	var res := _load(kind, path)
	# Content is looked up by file name, so that is its id whatever the file says.
	if res and "id" in res and res.get("id") != id:
		Log.warn(_CATEGORY, "%s '%s' says its id is '%s'" % [kind, id, res.get("id")])
		res.set("id", id)
	return res


func _all(kind: String) -> Array[Resource]:
	var out: Array[Resource] = []
	for id in ids(kind):
		var res := _fetch(kind, id)
		if res:
			out.append(res)
	return out


func _kind_cache(kind: String) -> Dictionary:
	if not _cache.has(kind):
		_cache[kind] = {}
	return _cache[kind]


func _load(kind: String, path: String) -> Resource:
	var steps: Array = _kinds[kind]
	var migrator: Callable = steps[0]
	var build: Callable = steps[1]
	var schema: SchemaMigrator = migrator.call()
	var result := DataFile.read(path, schema)
	if not result.ok:
		Log.error(_CATEGORY, result.error)
		return null
	var res: Resource = build.call(result.reader)
	for issue in result.reader.issues:
		Log.warn(_CATEGORY, issue)
	return res

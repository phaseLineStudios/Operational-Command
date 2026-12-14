class_name ContentService
extends Node
## Read-only access to the game's content (autoload [code]Content[/code]).
##
## Loads JSON content on first use: reads it, migrates it to the current
## schema, builds the typed resource and caches it by id. Problems in a file are
## logged as warnings; a missing or unreadable file gives null and an error.

const _CATEGORY := "Content"

## Folder holding one sub-folder per content kind; tests point this elsewhere.
@export_dir var data_dir: String = "res://data"
## Folder holding terrain brush resources.
@export_dir var brush_dir: String = "res://assets/terrain_brushes"

## Each content kind (its folder under [member data_dir]) -> [its migrator, its builder].
var _kinds: Dictionary[String, Array] = {
	"units": [UnitData.migrator, UnitData.from_dict],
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


func _fetch(kind: String, id: String) -> Resource:
	var cache := _kind_cache(kind)
	if not cache.has(id):
		var res := _load(kind, "%s/%s/%s.json" % [data_dir, kind, id])
		# Content is looked up by file name, so that is its id whatever the file says.
		if res and "id" in res and res.get("id") != id:
			Log.warn(_CATEGORY, "%s '%s' says its id is '%s'" % [kind, id, res.get("id")])
			res.set("id", id)
		cache[id] = res
	return cache[id]


func _all(kind: String) -> Array[Resource]:
	var out: Array[Resource] = []
	for file in DirAccess.get_files_at("%s/%s" % [data_dir, kind]):
		if file.get_extension() == "json":
			var res := _fetch(kind, file.get_basename())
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

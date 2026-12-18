class_name ScenarioData
extends Resource
## A playable mission: metadata, briefing, deployment and everything the author placed on the map.
##
## Pure data. Ids ([member terrain_id], [member Deployment.recruit_ids],
## [member PlacedUnit.unit_id]) are resolved by the content service, not here.

## Difficulty shown on mission select. Order matches the legacy files.
enum Difficulty { EASY, NORMAL, HARD }

## Unique id; equals the content file name.
@export var id: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
@export_file("*.png", "*.jpg") var preview_path: String = ""
## Id of the terrain the mission plays on.
@export var terrain_id: String = ""
@export var difficulty: Difficulty = Difficulty.EASY
## Pin position on the campaign map, 0–1 in each axis.
@export var map_position: Vector2 = Vector2.ZERO
## Position within its campaign.
@export var order: int = 0
## Mission start, as "YYYY-MM-DDTHH:MM:SS".
@export var start_time: String = "1983-01-01T12:00:00"
@export var weather: Weather = Weather.new()
@export var briefing: Briefing = null

@export_group("Intro video")
## Video played before the briefing; empty for none.
@export_file("*.ogv") var video_path: String = ""
@export var subtitles: Array[SubtitleCue] = []

@export_group("Content")
@export var deployment: Deployment = Deployment.new()
@export var units: Array[PlacedUnit] = []
@export var triggers: Array[ScenarioTrigger] = []
## Shared script code: functions and variables every trigger can use, setup that runs when
## the mission loads, and event handlers (functions named after events, e.g. onUnitDestroyed).
@export_multiline var mission_script: String = ""
@export var tasks: Array[ScenarioTask] = []
@export var drawings: Array[ScenarioDrawing] = []
@export var custom_commands: Array[CustomCommand] = []
## Orders for each side's commander; a side without one defends where it stands.
@export var commanders: Array[CommanderIntent] = []
## Minefields in place when the mission starts.
@export var minefields: Array[ScenarioMinefield] = []


## Schema history of scenario files; see [ScenarioMigrations].
static func migrator() -> SchemaMigrator:
	return ScenarioMigrations.migrator()


## The trigger with [param trigger_id], or null.
func find_trigger(trigger_id: String) -> ScenarioTrigger:
	for t in triggers:
		if t.id == trigger_id:
			return t
	return null


func to_dict() -> Dictionary:
	return {
		"id": id,
		"title": title,
		"description": description,
		"preview_path": preview_path,
		"terrain_id": terrain_id,
		"difficulty": Difficulty.find_key(difficulty),
		"map_position": DictReader.vec2_to_dict(map_position),
		"order": order,
		"start_time": start_time,
		"weather": weather.to_dict(),
		"briefing": briefing.to_dict() if briefing else null,
		"video_path": video_path,
		"subtitles": subtitles.map(func(c: SubtitleCue) -> Dictionary: return c.to_dict()),
		"deployment": deployment.to_dict(),
		"units": units.map(func(u: PlacedUnit) -> Dictionary: return u.to_dict()),
		"triggers": triggers.map(func(t: ScenarioTrigger) -> Dictionary: return t.to_dict()),
		"mission_script": mission_script,
		"tasks": tasks.map(func(t: ScenarioTask) -> Dictionary: return t.to_dict()),
		"drawings": drawings.map(func(d: ScenarioDrawing) -> Dictionary: return d.to_dict()),
		"custom_commands":
		custom_commands.map(func(c: CustomCommand) -> Dictionary: return c.to_dict()),
		"commanders": commanders.map(func(c: CommanderIntent) -> Dictionary: return c.to_dict()),
		"minefields": minefields.map(func(m: ScenarioMinefield) -> Dictionary: return m.to_dict()),
	}


static func from_dict(r: DictReader) -> ScenarioData:
	var s := ScenarioData.new()
	s.id = r.string("id")
	s.title = r.string("title")
	s.description = r.string("description")
	s.preview_path = r.string("preview_path")
	s.terrain_id = r.string("terrain_id")
	s.difficulty = r.enum_index("difficulty", Difficulty.keys(), s.difficulty) as Difficulty
	s.map_position = r.vec2("map_position")
	s.order = r.integer("order")
	s.start_time = r.string("start_time", s.start_time)
	s.weather = Weather.from_dict(r.child("weather"))
	if r.raw("briefing") != null:
		s.briefing = Briefing.from_dict(r.child("briefing"))
	s.video_path = r.string("video_path")
	for c in r.children("subtitles"):
		s.subtitles.append(SubtitleCue.from_dict(c))
	s.deployment = Deployment.from_dict(r.child("deployment"))
	for u in r.children("units"):
		s.units.append(PlacedUnit.from_dict(u))
	for t in r.children("triggers"):
		s.triggers.append(ScenarioTrigger.from_dict(t))
	s.mission_script = r.string("mission_script")
	for t in r.children("tasks"):
		s.tasks.append(ScenarioTask.from_dict(t))
	for d in r.children("drawings"):
		s.drawings.append(ScenarioDrawing.from_dict(d))
	for c in r.children("custom_commands"):
		s.custom_commands.append(CustomCommand.from_dict(c))
	for c in r.children("commanders"):
		s.commanders.append(CommanderIntent.from_dict(c))
	for m in r.children("minefields"):
		s.minefields.append(ScenarioMinefield.from_dict(m))
	return s


## The commander orders for [param side]; a default (defend in place) if the scenario has none.
func commander_for(side: Stance.Side) -> CommanderIntent:
	for c in commanders:
		if c.side == side:
			return c
	var c := CommanderIntent.new()
	c.side = side
	return c

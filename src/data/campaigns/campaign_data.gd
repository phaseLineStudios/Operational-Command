class_name CampaignData
extends Resource
## A campaign: an ordered series of scenarios with its own map and art.

## Unique id; equals the content file name.
@export var id: String = ""
@export var title: String = ""
## One-line teaser shown in lists.
@export var blurb: String = ""
@export_multiline var description: String = ""
## Image shown on campaign select.
@export_file("*.png", "*.jpg") var preview_path: String = ""
## Map shown behind the mission pins on mission select.
@export_file("*.png", "*.jpg") var scenario_bg_path: String = ""
## Scenario ids in campaign order.
@export var scenario_ids: Array[String] = []
## Position among campaigns on campaign select.
@export var order: int = 0


func to_dict() -> Dictionary:
	return {
		"id": id,
		"title": title,
		"blurb": blurb,
		"description": description,
		"preview_path": preview_path,
		"scenario_bg_path": scenario_bg_path,
		"scenario_ids": scenario_ids.duplicate(),
		"order": order,
	}


static func from_dict(r: DictReader) -> CampaignData:
	var c := CampaignData.new()
	c.id = r.string("id")
	c.title = r.string("title")
	c.blurb = r.string("blurb")
	c.description = r.string("description")
	c.preview_path = r.string("preview_path")
	c.scenario_bg_path = r.string("scenario_bg_path")
	c.scenario_ids = r.strings("scenario_ids")
	c.order = r.integer("order")
	return c


## Schema history of campaign files.
static func migrator() -> SchemaMigrator:
	return SchemaMigrator.new("campaign", [_v0_to_v1])


## Pre-rewrite file -> v1: "scenarios" renamed to "scenario_ids".
static func _v0_to_v1(old: Dictionary) -> Dictionary:
	var out := old.duplicate()
	out["scenario_ids"] = out.get("scenarios", [])
	out.erase("scenarios")
	return out

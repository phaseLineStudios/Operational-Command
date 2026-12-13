class_name Objective
extends Resource
## A mission objective listed in the briefing and scored at debrief.

## Unique id within the scenario; trigger scripts complete objectives by id.
@export var id: String = ""
@export var title: String = ""
## What counts as success, shown to the player.
@export var success: String = ""
## Points awarded when completed.
@export var score: int = 100


func to_dict() -> Dictionary:
	return {"id": id, "title": title, "success": success, "score": score}


static func from_dict(r: DictReader) -> Objective:
	var o := Objective.new()
	o.id = r.string("id")
	o.title = r.string("title")
	o.success = r.string("success")
	o.score = r.integer("score", o.score)
	return o

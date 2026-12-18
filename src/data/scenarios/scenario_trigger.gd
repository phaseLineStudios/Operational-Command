class_name ScenarioTrigger
extends Resource
## A map area plus a condition; its scripts run when it changes state.
##
## The trigger is active while its presence test and [member condition_expr] both
## hold for [member require_duration_s]. Runtime state lives in the trigger system,
## not here.

## Who must (or must not) be inside the area. Order matches the legacy files.
enum Presence {
	NONE,
	PLAYER_INSIDE,
	FRIEND_INSIDE,
	ENEMY_INSIDE,
	PLAYER_NOT_INSIDE,
	FRIEND_NOT_INSIDE,
	ENEMY_NOT_INSIDE,
}

## Area shape. Order matches the legacy files.
enum Shape { CIRCLE, RECT }

## Unique id within the scenario; scripts and custom commands refer to it.
@export var id: String = ""
@export var title: String = "Trigger"
@export var shape: Shape = Shape.CIRCLE
## Area centre in map metres.
@export var center_m: Vector2 = Vector2.ZERO
## Area size in metres; a circle uses x as its diameter.
@export var size_m: Vector2 = Vector2(50, 50)
@export var presence: Presence = Presence.NONE
## Seconds the conditions must hold before the trigger activates.
@export var require_duration_s: float = 0.0
## Activate at most once per mission.
@export var run_once: bool = false
## Script that returns true while the trigger may activate; empty counts as true.
@export_multiline var condition_expr: String = "return true"
## Script run when the trigger activates.
@export_multiline var on_activate_expr: String = ""
## Script run when the trigger deactivates.
@export_multiline var on_deactivate_expr: String = ""
## Indices into [member ScenarioData.units] that join the mission when this trigger activates.
@export var synced_units: Array[int] = []
## Indices into [member Deployment.slots] whose units join the mission when it activates.
@export var synced_slots: Array[int] = []
## Indices into [member ScenarioData.tasks] that wait for this trigger.
@export var synced_tasks: Array[int] = []


func to_dict() -> Dictionary:
	return {
		"id": id,
		"title": title,
		"shape": Shape.find_key(shape),
		"center_m": DictReader.vec2_to_dict(center_m),
		"size_m": DictReader.vec2_to_dict(size_m),
		"presence": Presence.find_key(presence),
		"require_duration_s": require_duration_s,
		"run_once": run_once,
		"condition_expr": condition_expr,
		"on_activate_expr": on_activate_expr,
		"on_deactivate_expr": on_deactivate_expr,
		"synced_units": synced_units.duplicate(),
		"synced_slots": synced_slots.duplicate(),
		"synced_tasks": synced_tasks.duplicate(),
	}


static func from_dict(r: DictReader) -> ScenarioTrigger:
	var t := ScenarioTrigger.new()
	t.id = r.string("id")
	t.title = r.string("title", t.title)
	t.shape = r.enum_index("shape", Shape.keys(), t.shape) as Shape
	t.center_m = r.vec2("center_m")
	t.size_m = r.vec2("size_m", Vector2.ZERO)
	t.presence = r.enum_index("presence", Presence.keys(), t.presence) as Presence
	t.require_duration_s = r.number("require_duration_s")
	t.run_once = r.boolean("run_once")
	t.condition_expr = r.string("condition_expr", t.condition_expr)
	if t.condition_expr.strip_edges() == "true":  # the old default, an expression; empty is true
		t.condition_expr = ""
	t.on_activate_expr = r.string("on_activate_expr")
	t.on_deactivate_expr = r.string("on_deactivate_expr")
	t.synced_units = _indices(r, "synced_units")
	t.synced_slots = _indices(r, "synced_slots")
	t.synced_tasks = _indices(r, "synced_tasks")
	return t


static func _indices(r: DictReader, key: String) -> Array[int]:
	var out: Array[int] = []
	var list: Variant = r.raw(key, [])
	if list is Array:
		for v: Variant in list:
			if v is int or v is float:
				var i: int = v
				out.append(i)
	return out

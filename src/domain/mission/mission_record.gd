class_name MissionRecord
extends RefCounted
## What happened to each unit during a mission, for the debrief: how it started and the
## casualties it caused.

## Each unit's strength, wounded and equipment when the mission started, by unit id.
var start: Dictionary[String, Vector3] = {}
## Enemy soldiers each unit put out of action, by unit id.
var kills: Dictionary[String, int] = {}


func _init(world: SimWorld) -> void:
	for u in world.units + world.waiting:
		start[u.id] = Vector3(u.strength, u.injured, u.equipment)
	world.events.unit_damaged.connect(_on_damaged)


func _on_damaged(u: SimUnit, casualties: int, _cause: SimEvents.Cause, source: SimUnit) -> void:
	if source and source.side != u.side:
		kills[source.id] = kills.get(source.id, 0) + casualties

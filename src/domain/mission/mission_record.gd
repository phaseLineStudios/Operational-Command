class_name MissionRecord
extends RefCounted
## What happened to each unit during a mission, for the debrief: how it started and the
## casualties it caused.

## Each unit's strength (x) and wounded (y) when the mission started, by unit id.
var start: Dictionary[String, Vector2] = {}
## Each unit's vehicles' conditions when the mission started, by unit id.
var start_vehicles: Dictionary[String, Array] = {}
## Enemy soldiers each unit put out of action, by unit id.
var kills: Dictionary[String, int] = {}


func _init(world: SimWorld) -> void:
	for u in world.units + world.waiting:
		start[u.id] = Vector2(u.strength, u.injured)
		start_vehicles[u.id] = u.vehicles.map(func(v: SimVehicle) -> int: return v.state)
	world.events.unit_damaged.connect(_on_damaged)


func _on_damaged(u: SimUnit, casualties: int, _cause: SimEvents.Cause, source: SimUnit) -> void:
	if source and source.side != u.side:
		kills[source.id] = kills.get(source.id, 0) + casualties

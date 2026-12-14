class_name ScenarioPick
extends RefCounted
## Something placed on the scenario map, by its index in the scenario's list: a unit, a player
## slot, a task, a trigger, a commander's area (index into [method ScenarioEdits.areas]) or a
## minefield.

## What was picked.
enum Kind { UNIT, SLOT, TASK, TRIGGER, AREA, MINEFIELD }

var kind: Kind
var index: int


func _init(p_kind: Kind, p_index: int) -> void:
	kind = p_kind
	index = p_index


## Same kind and index as [param other] (null never matches).
func equals(other: ScenarioPick) -> bool:
	return other != null and other.kind == kind and other.index == index

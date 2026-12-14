class_name ScenarioPick
extends RefCounted
## Something placed on the scenario map: a unit, a player slot, a task or a trigger, by its index
## in the scenario's list.

enum Kind { UNIT, SLOT, TASK, TRIGGER }

var kind: Kind
var index: int


func _init(p_kind: Kind, p_index: int) -> void:
	kind = p_kind
	index = p_index


## Same kind and index as [param other] (null never matches).
func equals(other: ScenarioPick) -> bool:
	return other != null and other.kind == kind and other.index == index

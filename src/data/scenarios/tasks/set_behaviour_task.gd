class_name SetBehaviourTask
extends ScenarioTask
## Change the unit's behaviour.

## Behaviour to switch to.
@export var behaviour: Stance.Behaviour = Stance.Behaviour.SAFE


func type_name() -> String:
	return "set_behaviour"


func _params_to_dict() -> Dictionary:
	return {"behaviour": Stance.Behaviour.find_key(behaviour)}


func _read_params(r: DictReader) -> void:
	behaviour = r.enum_index("behaviour", Stance.Behaviour.keys(), behaviour) as Stance.Behaviour

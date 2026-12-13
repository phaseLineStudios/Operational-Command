class_name SetCombatModeTask
extends ScenarioTask
## Change the unit's fire discipline.

## Combat mode to switch to.
@export var combat_mode: Stance.CombatMode = Stance.CombatMode.OPEN_FIRE


func type_name() -> String:
	return "set_combat_mode"


func _params_to_dict() -> Dictionary:
	return {"combat_mode": Stance.CombatMode.find_key(combat_mode)}


func _read_params(r: DictReader) -> void:
	combat_mode = (
		r.enum_index("combat_mode", Stance.CombatMode.keys(), combat_mode) as Stance.CombatMode
	)

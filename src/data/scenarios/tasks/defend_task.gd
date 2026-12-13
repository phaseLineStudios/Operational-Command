class_name DefendTask
extends ScenarioTask
## Hold an area around [member ScenarioTask.position_m].

## Radius of the defended area.
@export var radius_m: float = 100.0
## Seconds to hold before moving on; 0 holds indefinitely.
@export var hold_time_s: float = 0.0


func type_name() -> String:
	return "defend"


func _params_to_dict() -> Dictionary:
	return {"radius_m": radius_m, "hold_time_s": hold_time_s}


func _read_params(r: DictReader) -> void:
	radius_m = r.number("radius_m", radius_m)
	hold_time_s = r.number("hold_time_s", hold_time_s)

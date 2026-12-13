class_name PatrolTask
extends ScenarioTask
## Patrol an area around [member ScenarioTask.position_m].

## Radius of the patrolled area.
@export_range(10.0, 5000.0, 1.0) var radius_m: float = 150.0
## Seconds to pause at each patrol point.
@export_range(0.0, 36000.0, 1.0) var dwell_s: float = 0.0


func type_name() -> String:
	return "patrol"


func _params_to_dict() -> Dictionary:
	return {"radius_m": radius_m, "dwell_s": dwell_s}


func _read_params(r: DictReader) -> void:
	radius_m = r.number("radius_m", radius_m)
	dwell_s = r.number("dwell_s", dwell_s)

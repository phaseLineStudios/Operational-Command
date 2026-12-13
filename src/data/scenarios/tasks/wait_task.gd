class_name WaitTask
extends ScenarioTask
## Wait in place before the next task.

## Seconds to wait.
@export_range(0.0, 36000.0, 1.0) var duration_s: float = 60.0


func type_name() -> String:
	return "wait"


func _params_to_dict() -> Dictionary:
	return {"duration_s": duration_s}


func _read_params(r: DictReader) -> void:
	duration_s = r.number("duration_s", duration_s)

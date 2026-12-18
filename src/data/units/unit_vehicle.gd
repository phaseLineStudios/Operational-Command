class_name UnitVehicle
extends Resource
## Vehicles of one type in a unit, e.g. "4 × M60A3".

## Id of the [VehicleData].
@export var vehicle_id: String = ""
## How many the unit has.
@export_range(1, 100) var count: int = 1


func _init(p_vehicle_id: String = "", p_count: int = 1) -> void:
	vehicle_id = p_vehicle_id
	count = p_count


func to_dict() -> Dictionary:
	return {"vehicle_id": vehicle_id, "count": count}


static func from_dict(r: DictReader) -> UnitVehicle:
	return UnitVehicle.new(r.string("vehicle_id"), r.integer("count", 1))

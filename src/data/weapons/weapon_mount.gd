class_name WeaponMount
extends Resource
## Weapons of one type on a vehicle or with a team, and the rounds stowed for them, e.g.
## "1 × M68 105 mm, 63 rounds".

## Id of the [WeaponData].
@export var weapon_id: String = ""
## How many of the weapon there are.
@export_range(1, 100) var count: int = 1
## Rounds carried for all of them together.
@export_range(0, 100000) var rounds: int = 0


func _init(p_weapon_id: String = "", p_count: int = 1, p_rounds: int = 0) -> void:
	weapon_id = p_weapon_id
	count = p_count
	rounds = p_rounds


func to_dict() -> Dictionary:
	return {"weapon_id": weapon_id, "count": count, "rounds": rounds}


static func from_dict(r: DictReader) -> WeaponMount:
	return WeaponMount.new(r.string("weapon_id"), r.integer("count", 1), r.integer("rounds"))

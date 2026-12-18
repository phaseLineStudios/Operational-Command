class_name SimWeapon
extends RefCounted
## Weapons of one type on a vehicle or with a team in a mission, and the rounds left for them.

## The weapon type.
var data: WeaponData
## How many are fitted or carried.
var count: int
## Rounds left.
var rounds: int
## Rounds when full.
var capacity: int


func _init(p_data: WeaponData, p_count: int, p_rounds: int) -> void:
	data = p_data
	count = p_count
	rounds = p_rounds
	capacity = p_rounds

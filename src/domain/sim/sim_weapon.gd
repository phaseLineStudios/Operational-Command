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
## Mission time it may fire again.
var next_s: float = 0.0
## The target it is laid on; a new one takes [constant CombatSystem.AIM_S] to aim at.
var aimed_at: SimUnit = null


func _init(p_data: WeaponData, p_count: int, p_rounds: int) -> void:
	data = p_data
	count = p_count
	rounds = p_rounds
	capacity = p_rounds

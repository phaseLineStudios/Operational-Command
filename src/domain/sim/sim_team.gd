class_name SimTeam
extends RefCounted
## Soldiers of a unit who fight on foot when out of their vehicle, in a mission.

## Name from the unit's template, e.g. "Scout team 1".
var title: String
## Soldiers still fit to fight.
var men: int
## Its weapons and the rounds it carries.
var weapons: Array[SimWeapon] = []
## The vehicle it rides in; null: on foot.
var vehicle: SimVehicle = null


func _init(p_title: String, p_men: int, p_weapons: Array[SimWeapon]) -> void:
	title = p_title
	men = p_men
	weapons = p_weapons

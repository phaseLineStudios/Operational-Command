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
## Riding on top of an overfull [member vehicle] rather than inside: as open to small arms and
## shell splinters as men on foot.
var outside := false
## Vehicle type it rides by choice (any with room will do); empty: it goes on foot.
var rides: String = ""


func _init(p_title: String, p_men: int, p_weapons: Array[SimWeapon], p_rides := "") -> void:
	title = p_title
	men = p_men
	weapons = p_weapons
	rides = p_rides

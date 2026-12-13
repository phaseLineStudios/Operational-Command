class_name UnitState
extends Resource
## What one of the player's units carries between missions of a campaign.

## Personnel fit to fight.
@export var strength: float = 0.0
## Personnel wounded.
@export var injured: float = 0.0
## Equipment condition, 0–1.
@export_range(0.0, 1.0, 0.01) var equipment: float = 1.0
## Unit cohesion, 0–1.
@export_range(0.0, 1.0, 0.01) var cohesion: float = 1.0
## Rounds left per ammunition type.
@export var ammo: Dictionary[Ammo.Type, int] = {}
## Experience earned so far.
@export var experience: float = 0.0


## A fresh state for a unit straight from [param template]: full strength and full ammunition.
static func fresh(template: UnitData) -> UnitState:
	var s := UnitState.new()
	s.strength = template.strength
	s.ammo = template.ammo_caps.duplicate()
	s.experience = template.base_experience
	return s


func to_dict() -> Dictionary:
	var rounds := {}
	for type: Ammo.Type in ammo:
		rounds[Ammo.type_name(type)] = ammo[type]
	return {
		"strength": strength,
		"injured": injured,
		"equipment": equipment,
		"cohesion": cohesion,
		"ammo": rounds,
		"experience": experience,
	}


static func from_dict(r: DictReader) -> UnitState:
	var s := UnitState.new()
	s.strength = r.number("strength")
	s.injured = r.number("injured")
	s.equipment = r.number("equipment", s.equipment)
	s.cohesion = r.number("cohesion", s.cohesion)
	var rounds := r.child("ammo")
	for type in Ammo.all():
		if rounds.has(Ammo.type_name(type)):
			s.ammo[type] = rounds.integer(Ammo.type_name(type))
	s.experience = r.number("experience")
	return s

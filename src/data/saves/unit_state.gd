class_name UnitState
extends Resource
## What one of the player's units carries between missions of a campaign.

## Vehicle conditions, as [member vehicles] holds them.
const WORKING := "WORKING"
const IMMOBILISED := "IMMOBILISED"
const WEAPONS_OUT := "WEAPONS_OUT"
const DESTROYED := "DESTROYED"

## Personnel fit to fight, all told.
@export var strength: float = 0.0
## Personnel wounded.
@export var injured: float = 0.0
## Each of the template's vehicles in order, by condition: [constant WORKING],
## [constant IMMOBILISED], [constant WEAPONS_OUT] or [constant DESTROYED] (the names of
## [enum SimVehicle.State]); empty: all working, as the template has them.
@export var vehicles: Array[String] = []
## The crew left in each of those vehicles.
@export var crews: Array[int] = []
## Men left in each of the template's teams, in order.
@export var teams: Array[int] = []
## Men in no crew or team of the template (crews whose vehicle is gone, replacements not yet
## placed); they fill empty crews and teams first when the unit next goes into action.
@export var spare: int = 0
## Unit cohesion, 0–1.
@export_range(0.0, 1.0, 0.01) var cohesion: float = 1.0
## Rounds left per ammunition type.
@export var ammo: Dictionary[Ammo.Type, int] = {}
## Experience earned so far.
@export var experience: float = 0.0


## Vehicles needing a repair: immobilised or weapons out.
func damaged() -> int:
	return vehicles.count(IMMOBILISED) + vehicles.count(WEAPONS_OUT)


## Vehicles destroyed.
func destroyed() -> int:
	return vehicles.count(DESTROYED)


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
		"vehicles": vehicles.duplicate(),
		"crews": crews.duplicate(),
		"teams": teams.duplicate(),
		"spare": spare,
		"cohesion": cohesion,
		"ammo": rounds,
		"experience": experience,
	}


static func from_dict(r: DictReader) -> UnitState:
	var s := UnitState.new()
	s.strength = r.number("strength")
	s.injured = r.number("injured")
	for name in r.strings("vehicles"):
		s.vehicles.append(
			name if name in [WORKING, IMMOBILISED, WEAPONS_OUT, DESTROYED] else WORKING
		)
	s.crews = r.integers("crews")
	s.teams = r.integers("teams")
	s.spare = r.integer("spare")
	s.cohesion = r.number("cohesion", s.cohesion)
	var rounds := r.child("ammo")
	for type in Ammo.all():
		if rounds.has(Ammo.type_name(type)):
			s.ammo[type] = rounds.integer(Ammo.type_name(type))
	s.experience = r.number("experience")
	return s

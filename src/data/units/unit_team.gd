class_name UnitTeam
extends Resource
## Soldiers of a unit who fight on foot when out of their vehicle, with their weapons, e.g.
## "Scout team 1: 3 men, 2 × M16A1, 1 × M60, rides an M113A2".

## Name shown in the editor and the debrief, e.g. "Scout team 1".
@export var title: String = "Team"
## Soldiers in it.
@export_range(1, 50) var men: int = 4
## Vehicle type it rides in (a seat in the next one of that type with room); empty: on foot.
@export var rides: String = ""
## Its weapons, with the rounds it carries for them.
@export var weapons: Array[WeaponMount] = []


func to_dict() -> Dictionary:
	return {
		"title": title,
		"men": men,
		"rides": rides,
		"weapons": weapons.map(func(m: WeaponMount) -> Dictionary: return m.to_dict()),
	}


static func from_dict(r: DictReader) -> UnitTeam:
	var t := UnitTeam.new()
	t.title = r.string("title", t.title)
	t.men = r.integer("men", t.men)
	t.rides = r.string("rides")
	for m in r.children("weapons"):
		t.weapons.append(WeaponMount.from_dict(m))
	return t

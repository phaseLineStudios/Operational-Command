class_name VehicleData
extends Resource
## A vehicle type, e.g. "M60A3" or "BRDM-2": crew, seats, armour, weapons, movement and sights.
## Shared by every unit that has one. Numbers are real-world figures; [member notes] says where
## they come from.

## Best sight it has for darkness.
enum NightSight {
	## Daylight optics only (searchlight at most).
	NONE,
	## Image intensifier (starlight): sees by night, not through smoke.
	INTENSIFIER,
	## Thermal: sees by night and through smoke.
	THERMAL,
}

## How loud its engine and tracks are, which sets how far away it is heard.
enum EngineNoise { QUIET, NORMAL, LOUD }

## Unique id; equals the content file name.
@export var id: String = ""
@export var title: String = ""
## Crew who work it (driver, gunner, commander, loader).
@export_range(0, 20) var crew: int = 3
## Seats for passengers (a team that rides in it).
@export_range(0, 30) var seats: int = 0
@export_group("Armour")
## Front armour against kinetic rounds (APDS, AP bullets), mm of steel.
@export_range(0, 2000) var front_ke_mm: float = 0.0
## Front armour against shaped charges (HEAT, missiles, rockets), mm of steel.
@export_range(0, 2000) var front_heat_mm: float = 0.0
## Side and rear armour against kinetic rounds, mm of steel.
@export_range(0, 2000) var side_ke_mm: float = 0.0
## Side and rear armour against shaped charges, mm of steel.
@export_range(0, 2000) var side_heat_mm: float = 0.0
@export_group("Weapons")
## Weapons fitted, with the rounds stowed for them.
@export var weapons: Array[WeaponMount] = []
## The crew's own weapons, which they take when they bail out (count: for a full crew).
@export var crew_weapons: Array[WeaponMount] = []
@export_group("Movement")
@export var mobility: Mobility.Profile = Mobility.Profile.TRACKED
## Top speed on roads, km/h.
@export_range(0, 150) var road_speed_kph: float = 48.0
## Speed across open country, km/h.
@export_range(0, 100) var country_speed_kph: float = 30.0
@export_group("Spotting")
## How far its crew spots by day with its sights, metres.
@export_range(0, 10000) var spot_m: float = 2000.0
@export var night_sight: NightSight = NightSight.NONE
## Height, metres: taller vehicles are seen further and show over crests.
@export_range(0, 10) var height_m: float = 2.5
@export var noise: EngineNoise = EngineNoise.NORMAL
## Sources of the numbers, and what is still to check.
@export_multiline var notes: String = ""


## Armour on the side facing the shot: [param front] or side/rear, against [param kind].
func armour_mm(front: bool, kind: WeaponData.Penetrator) -> float:
	if kind == WeaponData.Penetrator.HEAT:
		return front_heat_mm if front else side_heat_mm
	return front_ke_mm if front else side_ke_mm


func to_dict() -> Dictionary:
	return {
		"id": id,
		"title": title,
		"crew": crew,
		"seats": seats,
		"armour":
		{
			"front_ke_mm": front_ke_mm,
			"front_heat_mm": front_heat_mm,
			"side_ke_mm": side_ke_mm,
			"side_heat_mm": side_heat_mm,
		},
		"weapons": weapons.map(func(m: WeaponMount) -> Dictionary: return m.to_dict()),
		"crew_weapons": crew_weapons.map(func(m: WeaponMount) -> Dictionary: return m.to_dict()),
		"mobility": Mobility.Profile.find_key(mobility),
		"road_speed_kph": road_speed_kph,
		"country_speed_kph": country_speed_kph,
		"spot_m": spot_m,
		"night_sight": NightSight.find_key(night_sight),
		"height_m": height_m,
		"noise": EngineNoise.find_key(noise),
		"notes": notes,
	}


static func from_dict(r: DictReader) -> VehicleData:
	var v := VehicleData.new()
	v.id = r.string("id")
	v.title = r.string("title")
	v.crew = r.integer("crew", v.crew)
	v.seats = r.integer("seats")
	var a := r.child("armour")
	v.front_ke_mm = a.number("front_ke_mm")
	v.front_heat_mm = a.number("front_heat_mm")
	v.side_ke_mm = a.number("side_ke_mm")
	v.side_heat_mm = a.number("side_heat_mm")
	for m in r.children("weapons"):
		v.weapons.append(WeaponMount.from_dict(m))
	for m in r.children("crew_weapons"):
		v.crew_weapons.append(WeaponMount.from_dict(m))
	v.mobility = r.enum_index("mobility", Mobility.Profile.keys(), v.mobility) as Mobility.Profile
	v.road_speed_kph = r.number("road_speed_kph", v.road_speed_kph)
	v.country_speed_kph = r.number("country_speed_kph", v.country_speed_kph)
	v.spot_m = r.number("spot_m", v.spot_m)
	v.night_sight = r.enum_index("night_sight", NightSight.keys(), v.night_sight) as NightSight
	v.height_m = r.number("height_m", v.height_m)
	v.noise = r.enum_index("noise", EngineNoise.keys(), v.noise) as EngineNoise
	v.notes = r.string("notes")
	return v


## Schema history of vehicle files. v1 is the first.
static func migrator() -> SchemaMigrator:
	return SchemaMigrator.new("vehicle", [func(d: Dictionary) -> Dictionary: return d])

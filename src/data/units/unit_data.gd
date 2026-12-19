class_name UnitData
extends Resource
## A unit template: what a unit type is, never what one unit is doing.
##
## Templates are shared by every unit of the type and must not change during
## play. Mission and campaign state (strength left, morale, experience gained)
## lives on runtime objects and in saves.

## NATO symbol unit type. Order matches the legacy files.
enum Kind {
	INFANTRY,
	MECHANIZED,
	MOTORIZED,
	ARMOR,
	ANTI_TANK,
	ANTI_AIR,
	ARTILLERY,
	MORTAR,
	RECON,
	ENGINEER,
	MEDICAL,
	SUPPLY,
	HQ,
	NONE,
}

## NATO symbol echelon. Order matches the legacy files.
enum Size {
	TEAM,
	SQUAD,
	SECTION,
	PLATOON,
	COMPANY,
	BATTALION,
	REGIMENT,
	BRIGADE,
	DIVISION,
	CORPS,
	ARMY,
	NONE
}

## Symbol modifier drawn in the top of the frame (APP-6 sector 1); HQ is drawn as a staff.
enum Modifier1 { NONE, HQ, BRIDGE, EOD }

## Symbol modifier drawn in the bottom of the frame (APP-6 sector 2).
enum Modifier2 { NONE, SUPPLY, AIR_DEFENCE, DEMOLITION, AIRBORNE, AMPHIBIOUS, RIVERINE, TRACKED }

## Speed of a unit with no vehicles, km/h.
const FOOT_KPH := 6.0

## Unique id; equals the content file name.
@export var id: String = ""
@export var title: String = ""
## Deployment role, e.g. "INF", "ARMOR", "SUPPORT", "HQ".
@export var role: String = "INF"
## Slot roles this unit may fill at deployment.
@export var allowed_slots: Array[String] = ["INF"]
## Deployment point cost.
@export var cost: int = 50
@export var size: Size = Size.PLATOON
@export var kind: Kind = Kind.INFANTRY
@export var modifier_1: Modifier1 = Modifier1.NONE
@export var modifier_2: Modifier2 = Modifier2.NONE
@export var is_engineer: bool = false
@export var is_medical: bool = false
## Its vehicles, by type; crews come with them.
@export var vehicles: Array[UnitVehicle] = []
## Its soldiers who fight on foot, with their weapons and the vehicles they ride.
@export var teams: Array[UnitTeam] = []
## Experience a newly recruited unit starts with.
@export var base_experience: float = 0.0
## Id of the [UnitCategory] used to group units in the editor.
@export var category_id: String = ""
## AI doctrine profile.
@export var doctrine: String = "nato_inf_1983"
@export var equipment_tags: Array[String] = []
@export_group("Stats")
## How far its soldiers spot on foot (binoculars), metres; vehicles' sights may see further.
@export var foot_spot_m: float = 1500.0
## Starting morale, 0–1.
@export_range(0.0, 1.0, 0.05) var morale: float = 0.9
## Strength fraction below which the unit counts as understrength.
@export_range(0.0, 1.0, 0.05) var understrength_threshold: float = 0.8
@export_group("Logistics")
## Rounds and stores carried besides what its weapons have: engineer stores, smoke and
## illumination for its mortars.
@export var stores: Dictionary[Ammo.Type, int] = {}
## Ammo fraction at or below which the unit reports low ammunition.
@export_range(0.0, 1.0, 0.01) var ammo_low_threshold: float = 0.25
## Ammo fraction at or below which the unit reports critical ammunition.
@export_range(0.0, 1.0, 0.01) var ammo_critical_threshold: float = 0.1
## Supplies this unit can hand out per second, by resource name ("fuel", "SMALL_ARMS", ...).
@export var throughput: Dictionary[String, float] = {}
## Kilograms of ammunition per second it hands to others when resupplying.
@export var supply_transfer_rate: float = 10.0
## Fuel per second it hands to others when refuelling, in percent of the receiver's tanks.
@export var fuel_transfer_rate: float = 10.0
## Range within which this unit resupplies others.
@export var supply_transfer_radius_m: float = 30.0

# Worked out by [method resolve] from the vehicles, teams and the library; not stored.
## Soldiers at full strength: every crew and team member.
var strength: int = 0
## How it moves: on foot without vehicles, wheeled if any vehicle has wheels, else tracked.
var mobility: Mobility.Profile = Mobility.Profile.FOOT
## Top speed of its slowest vehicle on roads, km/h; [constant FOOT_KPH] without vehicles.
var speed_kph: float = FOOT_KPH
## Reach of its longest direct-fire weapon, metres.
var range_m: float = 0.0
## How far it spots: its best vehicle sight or its soldiers on foot.
var spot_m: float = 1500.0
## Rounds per supply class: every weapon's rounds plus [member stores].
var ammo_caps: Dictionary[Ammo.Type, int] = {}
## shortcut: vehicles and weapons as the old unit-wide combat reads them; goes with step 4
## of docs/combat_model.md.
var equipment: Array[EquipmentItem] = []
## shortcut: a quarter of front + side kinetic armour, averaged over its vehicles, for the old
## unit-wide combat; goes with step 4 of docs/combat_model.md.
var defense: float = 0.0
## Vehicle or weapon ids [method resolve] could not find.
var problems: PackedStringArray = []
var _vehicle_types: Dictionary[String, VehicleData] = {}
var _weapon_types: Dictionary[String, WeaponData] = {}


## Work out strength, movement, reach, spotting and ammunition from the vehicles and teams,
## looking types up in [param library].
func resolve(library: EquipmentLibrary) -> void:
	problems.clear()
	_vehicle_types.clear()
	_weapon_types.clear()
	equipment.clear()
	ammo_caps = stores.duplicate()
	strength = 0
	range_m = 0.0
	spot_m = foot_spot_m
	speed_kph = INF
	var wheels := false
	var armour := 0.0
	var count := 0
	var seats: Dictionary[String, int] = {}  # free seats per vehicle type
	var widest: Dictionary[String, int] = {}  # most seats in one vehicle of the type
	for uv in vehicles:
		var v := library.vehicle(uv.vehicle_id)
		if v == null:
			problems.append("unknown vehicle '%s'" % uv.vehicle_id)
			continue
		_vehicle_types[uv.vehicle_id] = v
		strength += v.crew * uv.count
		seats[uv.vehicle_id] = seats.get(uv.vehicle_id, 0) + v.seats * uv.count
		widest[uv.vehicle_id] = v.seats
		count += uv.count
		armour += (v.front_ke_mm + v.side_ke_mm) * 0.25 * uv.count
		equipment.append(EquipmentItem.new(v.title, EquipmentItem.Category.VEHICLE, uv.count))
		_add_weapons(library, v.weapons, uv.count)
		for m in v.crew_weapons:  # carried out on a bail-out only: not in the unit's loads
			var w := library.weapon(m.weapon_id)
			if w:
				_weapon_types[m.weapon_id] = w
			else:
				problems.append("unknown weapon '%s'" % m.weapon_id)
		spot_m = maxf(spot_m, v.spot_m)
		speed_kph = minf(speed_kph, v.road_speed_kph)
		wheels = wheels or v.mobility == Mobility.Profile.WHEELED
	for t in teams:
		strength += t.men
		_add_weapons(library, t.weapons, 1)
		if t.men > 0 and t.weapons.is_empty():
			problems.append("%s has no weapons: it cannot fire" % t.title)
		if t.rides != "" and not seats.has(t.rides):
			problems.append("%s rides '%s', which the unit has none of" % [t.title, t.rides])
		elif t.rides != "":
			seats[t.rides] -= t.men
			if t.men > widest[t.rides]:
				problems.append(
					"%s: %d men, a '%s' seats %d" % [t.title, t.men, t.rides, widest[t.rides]]
				)
	for id in seats:
		if seats[id] < 0:
			problems.append("%d men too many for the seats in its '%s'" % [-seats[id], id])
	defense = armour / count if count > 0 else 0.0
	if count == 0:
		speed_kph = FOOT_KPH
		mobility = Mobility.Profile.FOOT
	else:
		mobility = Mobility.Profile.WHEELED if wheels else Mobility.Profile.TRACKED


func _add_weapons(library: EquipmentLibrary, mounts: Array[WeaponMount], times: int) -> void:
	for m in mounts:
		var w := library.weapon(m.weapon_id)
		if w == null:
			problems.append("unknown weapon '%s'" % m.weapon_id)
			continue
		_weapon_types[m.weapon_id] = w
		ammo_caps[w.ammo] = ammo_caps.get(w.ammo, 0) + m.rounds * times
		var item := EquipmentItem.new(
			w.title, EquipmentItem.Category.WEAPON, m.count * times, w.ammo
		)
		item.burst = w.rounds_per_shot
		item.range_m = w.max_range_m
		equipment.append(item)
		if not Ammo.is_indirect(w.ammo):
			range_m = maxf(range_m, w.max_range_m)


## The vehicle type [param id] as [method resolve] found it, or null.
func vehicle_type(id: String) -> VehicleData:
	return _vehicle_types.get(id)


## The weapon type [param id] as [method resolve] found it, or null.
func weapon_type(id: String) -> WeaponData:
	return _weapon_types.get(id)


## Items of one [param category] (worked out by [method resolve]).
func equipment_in(category: EquipmentItem.Category) -> Array[EquipmentItem]:
	return equipment.filter(func(e: EquipmentItem) -> bool: return e.category == category)


func to_dict() -> Dictionary:
	var caps := {}
	for type: Ammo.Type in stores:
		caps[Ammo.type_name(type)] = stores[type]
	return {
		"id": id,
		"title": title,
		"role": role,
		"allowed_slots": allowed_slots.duplicate(),
		"cost": cost,
		"size": Size.find_key(size),
		"kind": Kind.find_key(kind),
		"modifier_1": Modifier1.find_key(modifier_1),
		"modifier_2": Modifier2.find_key(modifier_2),
		"is_engineer": is_engineer,
		"is_medical": is_medical,
		"vehicles": vehicles.map(func(v: UnitVehicle) -> Dictionary: return v.to_dict()),
		"teams": teams.map(func(t: UnitTeam) -> Dictionary: return t.to_dict()),
		"base_experience": base_experience,
		"category_id": category_id,
		"doctrine": doctrine,
		"equipment_tags": equipment_tags.duplicate(),
		"stats":
		{
			"foot_spot_m": foot_spot_m,
			"morale": morale,
			"understrength_threshold": understrength_threshold,
		},
		"logistics":
		{
			"stores": caps,
			"ammo_low_threshold": ammo_low_threshold,
			"ammo_critical_threshold": ammo_critical_threshold,
			"throughput": throughput.duplicate(),
			"supply_transfer_rate": supply_transfer_rate,
			"fuel_transfer_rate": fuel_transfer_rate,
			"supply_transfer_radius_m": supply_transfer_radius_m,
		},
	}


## Schema history of unit files; see [UnitMigrations].
static func migrator() -> SchemaMigrator:
	return UnitMigrations.migrator()


## The unit in [param r]; [method resolve] it before use.
static func from_dict(r: DictReader) -> UnitData:
	var u := UnitData.new()
	u.id = r.string("id")
	u.title = r.string("title")
	u.role = r.string("role", u.role)
	if r.has("allowed_slots"):
		u.allowed_slots = r.strings("allowed_slots")
	u.cost = r.integer("cost", u.cost)
	u.size = r.enum_index("size", Size.keys(), u.size) as Size
	u.kind = r.enum_index("kind", Kind.keys(), u.kind) as Kind
	u.modifier_1 = r.enum_index("modifier_1", Modifier1.keys(), u.modifier_1) as Modifier1
	u.modifier_2 = r.enum_index("modifier_2", Modifier2.keys(), u.modifier_2) as Modifier2
	u.is_engineer = r.boolean("is_engineer")
	u.is_medical = r.boolean("is_medical")
	for v in r.children("vehicles"):
		u.vehicles.append(UnitVehicle.from_dict(v))
	for t in r.children("teams"):
		u.teams.append(UnitTeam.from_dict(t))
	u.base_experience = r.number("base_experience")
	u.category_id = r.string("category_id")
	u.doctrine = r.string("doctrine", u.doctrine)
	u.equipment_tags = r.strings("equipment_tags")
	var s := r.child("stats")
	u.foot_spot_m = s.number("foot_spot_m", u.foot_spot_m)
	u.morale = s.number("morale", u.morale)
	u.understrength_threshold = s.number("understrength_threshold", u.understrength_threshold)
	var l := r.child("logistics")
	var caps := l.dictionary("stores")
	for type_name: Variant in caps:
		var type := Ammo.from_name(str(type_name))
		var cap: Variant = caps[type_name]
		if type != Ammo.Type.NONE and (cap is int or cap is float):
			var cap_int: int = cap
			u.stores[type] = cap_int
		else:
			l.issues.append("%s.logistics.stores.%s: unknown ammo type" % [u.id, type_name])
	u.ammo_low_threshold = l.number("ammo_low_threshold", u.ammo_low_threshold)
	u.ammo_critical_threshold = l.number("ammo_critical_threshold", u.ammo_critical_threshold)
	u.throughput.assign(l.dictionary("throughput"))
	u.supply_transfer_rate = l.number("supply_transfer_rate", u.supply_transfer_rate)
	u.fuel_transfer_rate = l.number("fuel_transfer_rate", u.fuel_transfer_rate)
	u.supply_transfer_radius_m = l.number("supply_transfer_radius_m", u.supply_transfer_radius_m)
	return u

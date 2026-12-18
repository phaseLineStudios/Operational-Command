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

## Unique id; equals the content file name.
@export var id: String = ""
@export var title: String = ""
## Deployment role, e.g. "INF", "ARMOR", "SUPPORT", "HQ".
@export var role: String = "INF"
## Slot roles this unit may fill at deployment.
@export var allowed_slots: Array[String] = ["INF"]
## Deployment point cost.
@export var cost: int = 50
@export var mobility: Mobility.Profile = Mobility.Profile.FOOT
@export var size: Size = Size.PLATOON
@export var kind: Kind = Kind.INFANTRY
@export var modifier_1: Modifier1 = Modifier1.NONE
@export var modifier_2: Modifier2 = Modifier2.NONE
## Personnel at full strength.
@export var strength: int = 36
@export var is_engineer: bool = false
@export var is_medical: bool = false
@export var equipment: Array[EquipmentItem] = []
## Experience a newly recruited unit starts with.
@export var base_experience: float = 0.0
## Id of the [UnitCategory] used to group units in the editor.
@export var category_id: String = ""
## AI doctrine profile.
@export var doctrine: String = "nato_inf_1983"
@export var equipment_tags: Array[String] = []

@export_group("Stats")
@export var attack: float = 25.0
@export var defense: float = 15.0
@export var spot_m: float = 800.0
@export var range_m: float = 500.0
## Starting morale, 0–1.
@export_range(0.0, 1.0, 0.05) var morale: float = 0.9
@export var speed_kph: float = 50.0
## Strength fraction below which the unit counts as understrength.
@export_range(0.0, 1.0, 0.05) var understrength_threshold: float = 0.8

@export_group("Logistics")
## Ammunition capacity per type.
@export var ammo_caps: Dictionary[Ammo.Type, int] = {}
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


## Items of one [param category].
func equipment_in(category: EquipmentItem.Category) -> Array[EquipmentItem]:
	return equipment.filter(func(e: EquipmentItem) -> bool: return e.category == category)


func to_dict() -> Dictionary:
	var caps := {}
	for type: Ammo.Type in ammo_caps:
		caps[Ammo.type_name(type)] = ammo_caps[type]
	return {
		"id": id,
		"title": title,
		"role": role,
		"allowed_slots": allowed_slots.duplicate(),
		"cost": cost,
		"mobility": Mobility.Profile.find_key(mobility),
		"size": Size.find_key(size),
		"kind": Kind.find_key(kind),
		"modifier_1": Modifier1.find_key(modifier_1),
		"modifier_2": Modifier2.find_key(modifier_2),
		"strength": strength,
		"is_engineer": is_engineer,
		"is_medical": is_medical,
		"equipment": equipment.map(func(e: EquipmentItem) -> Dictionary: return e.to_dict()),
		"base_experience": base_experience,
		"category_id": category_id,
		"doctrine": doctrine,
		"equipment_tags": equipment_tags.duplicate(),
		"stats":
		{
			"attack": attack,
			"defense": defense,
			"spot_m": spot_m,
			"range_m": range_m,
			"morale": morale,
			"speed_kph": speed_kph,
			"understrength_threshold": understrength_threshold,
		},
		"logistics":
		{
			"ammo_caps": caps,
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


static func from_dict(r: DictReader) -> UnitData:
	var u := UnitData.new()
	u.id = r.string("id")
	u.title = r.string("title")
	u.role = r.string("role", u.role)
	if r.has("allowed_slots"):
		u.allowed_slots = r.strings("allowed_slots")
	u.cost = r.integer("cost", u.cost)
	u.mobility = r.enum_index("mobility", Mobility.Profile.keys(), u.mobility) as Mobility.Profile
	u.size = r.enum_index("size", Size.keys(), u.size) as Size
	u.kind = r.enum_index("kind", Kind.keys(), u.kind) as Kind
	u.modifier_1 = r.enum_index("modifier_1", Modifier1.keys(), u.modifier_1) as Modifier1
	u.modifier_2 = r.enum_index("modifier_2", Modifier2.keys(), u.modifier_2) as Modifier2
	u.strength = r.integer("strength", u.strength)
	u.is_engineer = r.boolean("is_engineer")
	u.is_medical = r.boolean("is_medical")
	for item in r.children("equipment"):
		u.equipment.append(EquipmentItem.from_dict(item))
	u.base_experience = r.number("base_experience")
	u.category_id = r.string("category_id")
	u.doctrine = r.string("doctrine", u.doctrine)
	u.equipment_tags = r.strings("equipment_tags")
	var s := r.child("stats")
	u.attack = s.number("attack", u.attack)
	u.defense = s.number("defense", u.defense)
	u.spot_m = s.number("spot_m", u.spot_m)
	u.range_m = s.number("range_m", u.range_m)
	u.morale = s.number("morale", u.morale)
	u.speed_kph = s.number("speed_kph", u.speed_kph)
	u.understrength_threshold = s.number("understrength_threshold", u.understrength_threshold)
	var l := r.child("logistics")
	var caps := l.dictionary("ammo_caps")
	for type_name: Variant in caps:
		var type := Ammo.from_name(str(type_name))
		var cap: Variant = caps[type_name]
		if type != Ammo.Type.NONE and (cap is int or cap is float):
			var cap_int: int = cap
			u.ammo_caps[type] = cap_int
		else:
			l.issues.append("%s.logistics.ammo_caps.%s: unknown ammo type" % [u.id, type_name])
	u.ammo_low_threshold = l.number("ammo_low_threshold", u.ammo_low_threshold)
	u.ammo_critical_threshold = l.number("ammo_critical_threshold", u.ammo_critical_threshold)
	u.throughput.assign(l.dictionary("throughput"))
	u.supply_transfer_rate = l.number("supply_transfer_rate", u.supply_transfer_rate)
	u.fuel_transfer_rate = l.number("fuel_transfer_rate", u.fuel_transfer_rate)
	u.supply_transfer_radius_m = l.number("supply_transfer_radius_m", u.supply_transfer_radius_m)
	return u

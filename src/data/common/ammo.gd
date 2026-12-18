class_name Ammo
extends RefCounted
## Ammunition types used by unit templates, logistics and fire missions.
##
## The order matches the legacy files, which stored ammo as an index into this list.

## Ammunition type. [constant NONE] marks equipment that uses no ammunition.
enum Type {
	NONE = -1,
	## Rifles and machine guns (5.56, 7.62, 9 mm).
	SMALL_ARMS,
	## Heavy crew-served weapons (.50 cal).
	HEAVY_WEAPONS,
	## 20–40 mm cannon (IFVs, AA guns).
	AUTOCANNON,
	## 90–125 mm tank main gun rounds.
	TANK_GUN,
	## Unguided anti-tank rockets (M72, RPG-7).
	AT_ROCKET,
	## Guided anti-tank missiles (TOW, MILAN).
	ATGM,
	MORTAR_AP,
	MORTAR_SMOKE,
	MORTAR_ILLUM,
	ARTILLERY_AP,
	ARTILLERY_SMOKE,
	ARTILLERY_ILLUM,
	## Stores for one minefield (an engineer task), not one mine.
	ENGINEER_MINE,
	## Charges for one demolition task.
	ENGINEER_DEMO,
	## One bridge (an AVLB's span).
	ENGINEER_BRIDGE,
}


## Name used in files, e.g. "TANK_GUN"; empty for [constant NONE].
static func type_name(type: Type) -> String:
	return "" if type == Type.NONE else str(Type.find_key(type))


## Parse a name written by [method type_name]; [constant NONE] when unknown or empty.
static func from_name(name: String) -> Type:
	return Type.get(name, Type.NONE)


## Every real ammunition type, excluding [constant NONE].
static func all() -> Array[Type]:
	var out: Array[Type] = []
	for v: int in Type.values():
		if v != Type.NONE:
			out.append(v as Type)
	return out


## Weight of one round, kg (links, fuzes and packing included, roughly): what resupply moves.
static func round_kg(type: Type) -> float:
	match type:
		Type.SMALL_ARMS:
			return 0.03
		Type.HEAVY_WEAPONS:
			return 0.12
		Type.AUTOCANNON:
			return 0.35
		Type.TANK_GUN:
			return 20.0
		Type.AT_ROCKET:
			return 2.5
		Type.ATGM:
			return 25.0
		Type.MORTAR_AP, Type.MORTAR_SMOKE, Type.MORTAR_ILLUM:
			return 13.0
		Type.ARTILLERY_AP, Type.ARTILLERY_SMOKE, Type.ARTILLERY_ILLUM:
			return 45.0
		Type.ENGINEER_MINE:  # one minefield task: about 50 anti-tank mines
			return 700.0
		Type.ENGINEER_DEMO:  # one demolition task: charges, detonators, cord
			return 60.0
		Type.ENGINEER_BRIDGE:
			return 13000.0
	return 1.0


## Rounds one weapon of [param type] usually fires per shot (a 4 s firing cycle): one shell or
## missile, a burst for machine guns, a few aimed shots for rifles.
static func default_burst(type: Type) -> int:
	match type:
		Type.SMALL_ARMS:
			return 5
		Type.HEAVY_WEAPONS:
			return 10
		Type.AUTOCANNON:
			return 5
	return 1


## Mortar and artillery rounds, fired as fire missions rather than direct fire.
static func is_indirect(type: Type) -> bool:
	return type >= Type.MORTAR_AP and type <= Type.ARTILLERY_ILLUM


## Engineer stores (mines, demolition charges, bridging), used by engineer tasks.
static func is_engineer(type: Type) -> bool:
	return type >= Type.ENGINEER_MINE and type <= Type.ENGINEER_BRIDGE

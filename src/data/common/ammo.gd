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
	ENGINEER_MINE,
	ENGINEER_DEMO,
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


## Mortar and artillery rounds, fired as fire missions rather than direct fire.
static func is_indirect(type: Type) -> bool:
	return type >= Type.MORTAR_AP and type <= Type.ARTILLERY_ILLUM


## Engineer stores (mines, demolition charges, bridging), used by engineer tasks.
static func is_engineer(type: Type) -> bool:
	return type >= Type.ENGINEER_MINE and type <= Type.ENGINEER_BRIDGE

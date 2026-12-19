class_name Deployment
extends Resource
## What the player may field in a scenario: points, slots, recruitable units and supply pools.

## Points available to spend on units.
@export var unit_points: int = 500
## Slots filled at unit selection.
@export var slots: Array[UnitSlot] = []
## Extra slots for reserve units.
@export var reserves: Array[UnitSlot] = []
## Ids of the unit templates the player may recruit.
@export var recruit_ids: Array[String] = []
## Personnel available to bring units back up to strength.
@export var replacement_pool: int = 0
## Repair points before the mission: 1 makes a damaged vehicle work again, 3 replace a
## destroyed one.
@export var repair_points: int = 10
## Ammunition available for resupply before the mission, per type.
@export var ammo_pools: Dictionary[Ammo.Type, int] = {}


func to_dict() -> Dictionary:
	var pools := {}
	for type: Ammo.Type in ammo_pools:
		pools[Ammo.type_name(type)] = ammo_pools[type]
	return {
		"unit_points": unit_points,
		"slots": slots.map(func(s: UnitSlot) -> Dictionary: return s.to_dict()),
		"reserves": reserves.map(func(s: UnitSlot) -> Dictionary: return s.to_dict()),
		"recruit_ids": recruit_ids.duplicate(),
		"replacement_pool": replacement_pool,
		"repair_points": repair_points,
		"ammo_pools": pools,
	}


static func from_dict(r: DictReader) -> Deployment:
	var d := Deployment.new()
	d.unit_points = r.integer("unit_points", d.unit_points)
	for s in r.children("slots"):
		d.slots.append(UnitSlot.from_dict(s))
	for s in r.children("reserves"):
		d.reserves.append(UnitSlot.from_dict(s))
	d.recruit_ids = r.strings("recruit_ids")
	d.replacement_pool = r.integer("replacement_pool", d.replacement_pool)
	d.repair_points = r.integer("repair_points", d.repair_points)
	var pools := r.child("ammo_pools")
	for type in Ammo.all():
		var key := Ammo.type_name(type)
		if pools.has(key):
			d.ammo_pools[type] = pools.integer(key)
	return d

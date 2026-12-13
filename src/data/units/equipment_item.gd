class_name EquipmentItem
extends Resource
## One line of a unit's equipment list, e.g. "4 × M60, small arms".

## Equipment group.
enum Category { VEHICLE, WEAPON, RADIO }

## Display name, e.g. "M60A3" or "AN/PRC-77".
@export var name: String = ""
## Which group the item belongs to.
@export var category: Category = Category.WEAPON
## How many the unit has.
@export_range(0, 1000) var count: int = 1
## Ammunition the item fires; [constant Ammo.Type.NONE] for vehicles, radios and melee.
@export var ammo: Ammo.Type = Ammo.Type.NONE


func _init(
	p_name: String = "",
	p_category: Category = Category.WEAPON,
	p_count: int = 1,
	p_ammo: Ammo.Type = Ammo.Type.NONE
) -> void:
	name = p_name
	category = p_category
	count = p_count
	ammo = p_ammo


func to_dict() -> Dictionary:
	return {
		"name": name,
		"category": Category.find_key(category),
		"count": count,
		"ammo": Ammo.type_name(ammo),
	}


static func from_dict(r: DictReader) -> EquipmentItem:
	return EquipmentItem.new(
		r.string("name"),
		r.enum_index("category", Category.keys(), Category.WEAPON) as Category,
		r.integer("count", 1),
		Ammo.from_name(r.string("ammo"))
	)

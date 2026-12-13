class_name PlacedUnit
extends Resource
## A unit the scenario author put on the map (enemies, allies, scripted friendlies).
##
## Placed units always start from their template at full strength; the player's
## own units come from deployment slots and carry campaign state through saves.

## Unique id within the scenario.
@export var id: String = ""
## Id of the [UnitData] template.
@export var unit_id: String = ""
@export var callsign: String = ""
## Start position in map metres.
@export var position_m: Vector2 = Vector2.ZERO
@export var side: Stance.Side = Stance.Side.FRIEND
@export var combat_mode: Stance.CombatMode = Stance.CombatMode.OPEN_FIRE
@export var behaviour: Stance.Behaviour = Stance.Behaviour.SAFE
## True when the player commands this unit by radio.
@export var playable: bool = false


func to_dict() -> Dictionary:
	return {
		"id": id,
		"unit_id": unit_id,
		"callsign": callsign,
		"position_m": DictReader.vec2_to_dict(position_m),
		"side": Stance.Side.find_key(side),
		"combat_mode": Stance.CombatMode.find_key(combat_mode),
		"behaviour": Stance.Behaviour.find_key(behaviour),
		"playable": playable,
	}


static func from_dict(r: DictReader) -> PlacedUnit:
	var u := PlacedUnit.new()
	u.id = r.string("id")
	u.unit_id = r.string("unit_id")
	u.callsign = r.string("callsign", "unit")
	u.position_m = r.vec2("position_m")
	u.side = r.enum_index("side", Stance.Side.keys(), u.side) as Stance.Side
	u.combat_mode = (
		r.enum_index("combat_mode", Stance.CombatMode.keys(), u.combat_mode) as Stance.CombatMode
	)
	u.behaviour = (
		r.enum_index("behaviour", Stance.Behaviour.keys(), u.behaviour) as Stance.Behaviour
	)
	u.playable = r.boolean("playable")
	return u

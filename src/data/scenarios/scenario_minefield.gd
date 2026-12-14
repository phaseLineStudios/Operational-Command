class_name ScenarioMinefield
extends Resource
## A minefield the author laid before the mission starts.

## Centre, in terrain metres.
@export var position_m: Vector2 = Vector2.ZERO
@export var radius_m: float = 50.0
## Side whose mines these are; they only harm the other side.
@export var side: Stance.Side = Stance.Side.ENEMY


func to_dict() -> Dictionary:
	return {
		"position_m": DictReader.vec2_to_dict(position_m),
		"radius_m": radius_m,
		"side": Stance.Side.find_key(side),
	}


static func from_dict(r: DictReader) -> ScenarioMinefield:
	var m := ScenarioMinefield.new()
	m.position_m = r.vec2("position_m")
	m.radius_m = r.number("radius_m", m.radius_m)
	m.side = r.enum_index("side", Stance.Side.keys(), m.side) as Stance.Side
	return m

class_name IntentArea
extends Resource
## A place a side's commander is told about: ground to hold, ground to take, or a line to
## fall back to.

## What the commander does with the area.
enum Kind { HOLD, TAKE, FALL_BACK }

@export var kind: Kind = Kind.HOLD
## Shown in the editor, e.g. "OBJ BRIDGE".
@export var name: String = ""
@export var center_m: Vector2 = Vector2.ZERO
@export var radius_m: float = 200.0


func to_dict() -> Dictionary:
	return {
		"kind": Kind.find_key(kind),
		"name": name,
		"center_m": DictReader.vec2_to_dict(center_m),
		"radius_m": radius_m,
	}


static func from_dict(r: DictReader) -> IntentArea:
	var a := IntentArea.new()
	a.kind = r.enum_index("kind", Kind.keys(), a.kind) as Kind
	a.name = r.string("name")
	a.center_m = r.vec2("center_m")
	a.radius_m = r.number("radius_m", a.radius_m)
	return a

class_name TerrainLabel
extends Resource
## A place name or other text printed on the map.

## Unique id within the terrain.
@export var id: int = 0
@export var text: String = ""
## Position in map metres.
@export var pos: Vector2 = Vector2.ZERO
## Font size in pixels.
@export var size: int = 16
## Rotation in degrees.
@export var rot: float = 0.0
## Draw order.
@export var z: int = 0


func to_dict() -> Dictionary:
	return {
		"id": id,
		"text": text,
		"pos": DictReader.vec2_to_dict(pos),
		"size": size,
		"rot": rot,
		"z": z,
	}


static func from_dict(r: DictReader) -> TerrainLabel:
	var l := TerrainLabel.new()
	l.id = r.integer("id")
	l.text = r.string("text")
	l.pos = r.vec2("pos")
	l.size = r.integer("size", l.size)
	l.rot = r.number("rot")
	l.z = r.integer("z")
	return l

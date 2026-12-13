class_name TerrainPoint
extends Resource
## A point feature (building, bridge symbol) placed on the map.

## Unique id within the terrain.
@export var id: int = 0
## Id of the [TerrainBrush], i.e. its file name in res://assets/terrain_brushes/.
@export var brush_id: String = ""
## Position in map metres.
@export var pos: Vector2 = Vector2.ZERO
## Rotation in degrees.
@export var rot: float = 0.0
@export var scale: float = 1.0


func to_dict() -> Dictionary:
	return {
		"id": id,
		"brush_id": brush_id,
		"pos": DictReader.vec2_to_dict(pos),
		"rot": rot,
		"scale": scale,
	}


static func from_dict(r: DictReader) -> TerrainPoint:
	var p := TerrainPoint.new()
	p.id = r.integer("id")
	p.brush_id = r.string("brush_id")
	p.pos = r.vec2("pos")
	p.rot = r.number("rot")
	p.scale = r.number("scale", p.scale)
	return p

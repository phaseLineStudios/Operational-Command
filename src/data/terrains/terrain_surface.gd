class_name TerrainSurface
extends Resource
## An area feature (woodland, water, town) drawn as a polygon.

## Unique id within the terrain.
@export var id: int = 0
## Id of the [TerrainBrush], i.e. its file name in res://assets/terrain_brushes/.
@export var brush_id: String = ""
## Polygon corners in map metres.
@export var points: PackedVector2Array = []
@export var closed: bool = true


func to_dict() -> Dictionary:
	return {
		"id": id,
		"brush_id": brush_id,
		"points": Array(points).map(DictReader.vec2_to_dict),
		"closed": closed,
	}


static func from_dict(r: DictReader) -> TerrainSurface:
	var s := TerrainSurface.new()
	s.id = r.integer("id")
	s.brush_id = r.string("brush_id")
	s.points = r.vec2_list("points")
	s.closed = r.boolean("closed", true)
	return s

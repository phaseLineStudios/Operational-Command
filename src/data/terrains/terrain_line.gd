class_name TerrainLine
extends Resource
## A linear feature (road, creek, power line) drawn as a polyline.

## Unique id within the terrain.
@export var id: int = 0
## Id of the [TerrainBrush], i.e. its file name in res://assets/terrain_brushes/.
@export var brush_id: String = ""
## Line points in map metres.
@export var points: PackedVector2Array = []
@export var closed: bool = false
@export var width_px: float = 1.0


func to_dict() -> Dictionary:
	return {
		"id": id,
		"brush_id": brush_id,
		"points": Array(points).map(DictReader.vec2_to_dict),
		"closed": closed,
		"width_px": width_px,
	}


static func from_dict(r: DictReader) -> TerrainLine:
	var l := TerrainLine.new()
	l.id = r.integer("id")
	l.brush_id = r.string("brush_id")
	l.points = r.vec2_list("points")
	l.closed = r.boolean("closed")
	l.width_px = r.number("width_px", l.width_px)
	return l

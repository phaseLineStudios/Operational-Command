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
## Text beside the symbol, in place of the brush's [member TerrainBrush.point_label] (a church's
## or a farm's name); empty for the brush's.
@export var label: String = ""
## Footprint in metres (along [member rot], across), e.g. an imported building's; zero to use
## the brush's symbol size times [member scale].
@export var size_m: Vector2 = Vector2.ZERO


func to_dict() -> Dictionary:
	return {
		"id": id,
		"brush_id": brush_id,
		"pos": DictReader.vec2_to_dict(pos),
		"rot": rot,
		"scale": scale,
		"size_m": DictReader.vec2_to_dict(size_m),
		"label": label,
	}


static func from_dict(r: DictReader) -> TerrainPoint:
	var p := TerrainPoint.new()
	p.id = r.integer("id")
	p.brush_id = r.string("brush_id")
	p.pos = r.vec2("pos")
	p.rot = r.number("rot")
	p.scale = r.number("scale", p.scale)
	p.size_m = r.vec2("size_m")
	p.label = r.string("label")
	return p


## Size drawn on the map, for a brush whose symbol is [param symbol_m] metres across.
func footprint(symbol_m: float) -> Vector2:
	return size_m if size_m != Vector2.ZERO else Vector2.ONE * symbol_m * maxf(0.01, scale)

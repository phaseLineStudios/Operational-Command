class_name DrawingStamp
extends ScenarioDrawing
## An image stamped on the map, e.g. a waypoint marker, with an optional label.

@export_file("*.png", "*.jpg", "*.webp") var texture_path: String = ""
## Tint applied to the texture.
@export var modulate: Color = Color.WHITE
## Centre in map metres.
@export var position_m: Vector2 = Vector2.ZERO
@export_range(0.05, 10.0, 0.01) var scale: float = 1.0
@export_range(-360.0, 360.0, 0.1) var rotation_deg: float = 0.0
@export var label: String = ""


func type_name() -> String:
	return "stamp"


func _fields_to_dict() -> Dictionary:
	return {
		"texture_path": texture_path,
		"modulate": modulate.to_html(),
		"position_m": DictReader.vec2_to_dict(position_m),
		"scale": scale,
		"rotation_deg": rotation_deg,
		"label": label,
	}


func _read_fields(r: DictReader) -> void:
	texture_path = r.string("texture_path")
	modulate = r.color("modulate", modulate)
	position_m = r.vec2("position_m")
	scale = r.number("scale", scale)
	rotation_deg = r.number("rotation_deg")
	label = r.string("label")

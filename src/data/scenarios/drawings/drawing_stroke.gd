class_name DrawingStroke
extends ScenarioDrawing
## A freehand pen line.

@export var color: Color = Color.WHITE
@export var width_px: float = 3.0
## Line points in map metres.
@export var points_m: PackedVector2Array = []


func type_name() -> String:
	return "stroke"


func _fields_to_dict() -> Dictionary:
	return {
		"color": color.to_html(),
		"width_px": width_px,
		"points_m": Array(points_m).map(DictReader.vec2_to_dict),
	}


func _read_fields(r: DictReader) -> void:
	color = r.color("color", color)
	width_px = r.number("width_px", width_px)
	points_m = r.vec2_list("points_m")

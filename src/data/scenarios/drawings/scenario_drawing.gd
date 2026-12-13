class_name ScenarioDrawing
extends Resource
## A drawing the scenario author put on the map overlay: a pen stroke or a stamp.

## Unique id within the scenario.
@export var id: String = ""
@export var visible: bool = true
## Overlay layer; higher layers draw on top.
@export var layer: int = 0
## Draw order within a layer.
@export var order: int = 0
@export_range(0.0, 1.0, 0.01) var opacity: float = 1.0


## Name used in files: "stroke" or "stamp". Every subclass overrides this.
func type_name() -> String:
	return ""


func to_dict() -> Dictionary:
	var d := {
		"type": type_name(),
		"id": id,
		"visible": visible,
		"layer": layer,
		"order": order,
		"opacity": opacity,
	}
	d.merge(_fields_to_dict())
	return d


## The drawing subclass for a file's "type", or null (with an issue recorded) when unknown.
static func from_dict(r: DictReader) -> ScenarioDrawing:
	var type := r.string("type")
	var drawing: ScenarioDrawing = null
	match type:
		"stroke":
			drawing = DrawingStroke.new()
		"stamp":
			drawing = DrawingStamp.new()
		_:
			r.issues.append("drawing %s: unknown type '%s'" % [r.string("id"), type])
			return null
	drawing.id = r.string("id")
	drawing.visible = r.boolean("visible", true)
	drawing.layer = r.integer("layer")
	drawing.order = r.integer("order")
	drawing.opacity = r.number("opacity", 1.0)
	drawing._read_fields(r)
	return drawing


## Subclass fields for [method to_dict].
func _fields_to_dict() -> Dictionary:
	return {}


## Read subclass fields written by [method _fields_to_dict].
func _read_fields(_r: DictReader) -> void:
	pass

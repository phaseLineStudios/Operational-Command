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

## The file's data when its type is unknown to this build; written back unchanged
## and not drawn.
var unknown_data: Dictionary = {}


## Name used in files: "stroke" or "stamp". Every subclass overrides this.
func type_name() -> String:
	return ""


func to_dict() -> Dictionary:
	if not unknown_data.is_empty():
		return unknown_data.duplicate(true)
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


## The drawing subclass for a file's "type". An unknown type gives a plain
## [ScenarioDrawing] holding [member unknown_data], and an issue is recorded.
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
			drawing = ScenarioDrawing.new()
			drawing.unknown_data = r.to_dict()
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

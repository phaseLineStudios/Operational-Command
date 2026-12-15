extends Node3D
## A bare bulb hanging on its cable. Its glass, socket and cable cast no shadow: the light sits
## inside them, so they would shade the whole tent.


func _ready() -> void:
	for node in find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

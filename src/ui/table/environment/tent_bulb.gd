@tool
extends Node3D
## A bare bulb hanging on its cable. Its glass, socket and cable cast no shadow: the light sits
## inside them, so they would shade the whole tent. Its brightness and shadows are set here, not
## on the instanced lights, so a scene re-saved in the editor keeps them (and a bake sees them).

## Brightness of the bulb's light.
@export var energy := 0.7:
	set(v):
		energy = v
		_apply()
## Whether the bulb casts shadows. Each shadowed bulb draws the scene six more times (a cube).
@export var shadows := true:
	set(v):
		shadows = v
		_apply()


func _ready() -> void:
	for node in find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_apply()


func _apply() -> void:
	var light := get_node_or_null("Light") as OmniLight3D
	if light:
		light.light_energy = energy
		light.shadow_enabled = shadows

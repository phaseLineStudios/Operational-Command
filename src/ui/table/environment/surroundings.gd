class_name Surroundings
extends Node3D
## The scene outside the tent (forest, ground, ambience). [SkyController] places it and passes
## on the hour and the weather.

## Ground material parameter: rough when dry, glossy when wet.
const ROUGHNESS := &"roughness_scale"

@onready var _ambience: Ambience = %EnvSoundController
@onready var _ground: MeshInstance3D = %Terrain.get_node("Terrain")


func _ready() -> void:
	(%Helpers as Node3D).visible = false


## The hour of day changed (0 to 23).
func set_hour(hour: int) -> void:
	_ambience.set_hour(hour)


## Wet ground and weather sounds for [param w] in [param month].
func set_weather(w: Weather, month: int) -> void:
	var mat := _ground.get_surface_override_material(0) as ShaderMaterial
	if mat:
		mat.set_shader_parameter(ROUGHNESS, 0.1 if w.rain > 0.0 else 1.0)
	_ambience.set_weather(w, month)

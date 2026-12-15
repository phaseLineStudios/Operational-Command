@tool
class_name SkyController
extends WorldEnvironment
## Sky, sun, moon and weather over the command post. Set [member time_of_day] and call
## [method set_weather]; the [member surroundings] scene (forest, ambience) follows both.

## Below this change in sun height the sky shader is not updated again.
const SUN_EPSILON := 0.001

## Time of day in seconds after midnight.
@export_range(0.0, 86400.0, 1.0) var time_of_day := 43200.0:
	set(value):
		time_of_day = fposmod(value, 86400.0)
		if is_node_ready():
			_update_time()

## The scene around the tent, placed under [member env_anchor].
@export var surroundings_scene: PackedScene = preload("res://ui/table/environment/forest.tscn")

@export_group("Nodes")
## Turns once a day; carries the sun and moon.
@export var sun_moon_parent: Node3D
## The sun's marker; its height is the sun height.
@export var sun_root: MeshInstance3D
## The moon's marker.
@export var moon_root: MeshInstance3D
## Sunlight.
@export var sun: DirectionalLight3D
## Moonlight.
@export var moon: DirectionalLight3D
## Where [member surroundings_scene] is placed.
@export var env_anchor: Node3D
## Parent of the weather effects.
@export var weather: Node3D
## Rain particles.
@export var rain_node: GPUParticles3D
## Falling snow, used in place of the rain in winter.
@export var snow_node: GPUParticles3D

@export_group("Sun & Moon")
## Sun casts shadows.
@export var sun_shadow := true
## Moon casts shadows.
@export var moon_shadow := true

@export_group("Sky")
## Sky colours and shapes.
@export var sky_preset: SkyPreset
## Turns the sun's path around the vertical axis.
@export_range(0, 36.0, 0.1) var sky_rotation := 0.0
## Cloud cover in dry weather (0 to 1); rain adds to it.
@export_range(0, 1, 0.001) var cloud_coverage := 0.5
## Clouds drift.
@export var animate_clouds := true
## Stars turn.
@export var animate_star_map := true

@export_group("Fog Curve")
## Fog density (y, 0 to 0.3) by visibility (x, 0 to 1 = 0 to 10 km); null uses a built-in table.
@export var fog_visibility_curve: Curve
## Least fog density: the haze under the trees that shows light shafts, even in clear weather.
@export_range(0.0, 0.05, 0.001) var forest_haze := 0.015

## The scene around the tent, once placed.
var surroundings: Surroundings

var _rain_mm_h := 0.0
var _snow := false
var _fog_m := 10000.0
var _wind_speed := 0.0
var _wind_dir_deg := 0.0
var _clouds := 0.5
var _dimming := 1.0
var _cached_sun := -1.0
## The player allows volumetric fog (settings); without it the weather's fog is depth fog.
var _volumetric := true


func _ready() -> void:
	add_to_group(SettingsFile.GROUP)
	var volumetric: bool = SettingsFile.value(SettingsFile.open(), "video/fog")
	_volumetric = volumetric
	if env_anchor and surroundings_scene:
		surroundings = surroundings_scene.instantiate()
		env_anchor.add_child(surroundings)
	_clouds = cloud_coverage
	_update_time()


## Apply [param w] (rain, fog, wind) and the [param month] (1 to 12, for snow).
func set_weather(w: Weather, month: int) -> void:
	_rain_mm_h = w.rain
	_snow = Weather.winter(month)
	RenderingServer.global_shader_parameter_set(&"snow_cover", 1.0 if _snow else 0.0)
	_fog_m = w.fog_m
	_wind_speed = w.wind_speed_m
	_wind_dir_deg = w.wind_dir
	_clouds = cloud_coverage
	_dimming = 1.0
	if _rain_mm_h > 0.0:
		_clouds = 1.0  # rain falls from a closed sky
		_dimming = remap(_rain_mm_h, 0.0, 50.0, 1.0, 0.3)
	_update_rain()
	_update_fog()
	if surroundings:
		surroundings.set_weather(w, month)
	_cached_sun = -1.0
	_update_time()


func _update_time() -> void:
	if not (sun_moon_parent and sun_root and sun and moon):
		return
	sun_moon_parent.rotation_degrees = Vector3(time_of_day / 86400.0 * 360.0, sky_rotation, 0.0)
	if sky_preset:
		_update_lights()
		_update_sky()
	if surroundings:
		surroundings.set_hour(int(time_of_day / 3600.0))


func _update_lights() -> void:
	var height := sun_root.global_position.y + 0.5
	var light_dim := remap(_dimming, 0.3, 1.0, 0.35, 1.0)
	sun.light_color = sky_preset.sun_light_color.gradient.sample(height)
	sun.light_energy = clampf(sky_preset.sun_light_intensity.sample(height), 0.0, 1.0) * light_dim
	# Under rain clouds or thick fog the sun is a bright haze: weak, and no hard shadows.
	var overcast := _rain_mm_h > 0.0 or _fog_m < 1000.0
	if overcast:
		sun.light_energy *= 0.2
	moon.light_color = sky_preset.moon_light_color.gradient.sample(height)
	moon.light_energy = (
		clampf(sky_preset.moon_light_intensity.sample(height), 0.0, 1.0) * light_dim
	)
	# A light without energy casts no visible shadow, but its shadow maps still cost a pass.
	sun.shadow_enabled = sun_shadow and sun.light_energy > 0.0 and not overcast
	moon.shadow_enabled = moon_shadow and moon.light_energy > 0.0


func _update_sky() -> void:
	var height := sun_root.global_position.y / 2.0 + 0.5
	if absf(height - _cached_sun) < SUN_EPSILON:
		return
	_cached_sun = height
	var p := sky_preset
	var m := environment.sky.sky_material as ShaderMaterial
	var sky_dim := remap(_dimming, 0.3, 1.0, 0.15, 1.0)
	var sky := p.base_sky_color.gradient.sample(height) * sky_dim
	if _rain_mm_h > 0.0:
		var grey := sky.r * 0.299 + sky.g * 0.587 + sky.b * 0.114
		sky = sky.lerp(Color(grey, grey, grey, sky.a), remap(_rain_mm_h, 0.0, 50.0, 0.0, 0.6))
	var wind := deg_to_rad(_wind_dir_deg)
	var values := {
		"b_anim_stars": animate_star_map,
		"b_anim_clouds": animate_clouds,
		"base_color": sky,
		"base_cloud_color":
		p.base_cloud_color.gradient.sample(height).lerp(
			p.overcast_cloud_color.gradient.sample(height), _clouds
		),
		"horizon_size": p.horizon_size,
		"horizon_alpha": p.horizon_alpha,
		"horizon_fog_color": p.horizon_fog_color.gradient.sample(height) * sky_dim,
		"cloud_type": 1,
		"cloud_density": p.cloud_density,
		"mg_size": p.cloud_glow,
		"cloud_speed": clampf(_wind_speed * 0.001, 0.0, 10.0),
		"cloud_direction": Vector2(sin(wind), -cos(wind)),
		"cloud_coverage": _clouds,
		"absorption": p.cloud_light_absorbtion,
		"henyey_greenstein_level": p.anisotropy,
		"cloud_edge": p.cloud_edge,
		"dynamic_cloud_brightness": p.cloud_brightness * _dimming,
		"horizon_uv_curve": p.cloud_uv_curvature,
		"sun_radius": p.sun_radius,
		"sun_disc_color": p.sun_disc_color.gradient.sample(height),
		"sun_glow_color": p.sun_glow.gradient.sample(height),
		"sun_edge_blur": p.sun_edge_blur,
		"sun_glow_intensity": p.sun_glow_intensity,
		"sunlight_color": p.sun_light_color.gradient.sample(height),
		"moon_radius": p.moon_radius,
		"moon_glow_color": p.moon_glow_color.gradient.sample(height),
		"moon_edge_blur": p.moon_edge_blur,
		"moon_glow_intensity": p.moon_glow_intensity,
		"moon_light_color": p.moon_light_color.gradient.sample(height),
		"star_color": p.star_color,
		"star_brightness": p.star_brightness,
		"twinkle_speed": p.twinkle_speed,
		"twinkle_scale": p.twinkle_scale,
		"star_resolution": p.star_resolution,
		"star_speed": p.star_speed,
	}
	for key: String in values:
		m.set_shader_parameter(key, values[key])


func _update_rain() -> void:
	if snow_node:
		snow_node.emitting = _rain_mm_h > 0.0 and _snow
		if snow_node.emitting:
			snow_node.amount = int(remap(minf(_rain_mm_h, 10.0), 0.0, 10.0, 4000.0, 16000.0))
	if rain_node == null:
		return
	rain_node.emitting = _rain_mm_h > 0.0 and not (_snow and snow_node)
	if not rain_node.emitting:
		return
	# The particles fill the view through the door, out to where the fog takes over.
	rain_node.amount = int(remap(_rain_mm_h, 0.0, 50.0, 3000.0, 16000.0))
	var mat := rain_node.process_material as ParticleProcessMaterial
	if mat:
		var v := remap(_rain_mm_h, 0.0, 50.0, 2.0, 8.0)
		mat.direction = Vector3.DOWN
		mat.initial_velocity_min = v * 0.95
		mat.initial_velocity_max = v * 1.05
		var wind := deg_to_rad(_wind_dir_deg)
		mat.gravity = Vector3(
			-sin(wind) * _wind_speed * 0.02,
			remap(_rain_mm_h, 0.0, 50.0, -9.8, -20.0),
			cos(wind) * _wind_speed * 0.02
		)


func _update_fog() -> void:
	var density := (
		fog_visibility_curve.sample(clampf(_fog_m / 10000.0, 0.0, 1.0))
		if fog_visibility_curve
		else fog_density(_fog_m)
	)
	if _rain_mm_h > 0.0:
		density = maxf(density, remap(_rain_mm_h, 0.0, 50.0, 0.0, 0.15))
	density = clampf(maxf(density, forest_haze), 0.0, 0.3)
	# shortcut: depth fog only approximates the volumetric look, tune it if players use it
	environment.fog_enabled = density > 0.0 and not _volumetric
	environment.fog_density = density * 0.2
	environment.volumetric_fog_enabled = density > 0.0 and _volumetric
	environment.volumetric_fog_density = density


## Take the volumetric fog setting from [param cfg].
func apply_settings(cfg: ConfigFile) -> void:
	var volumetric: bool = SettingsFile.value(cfg, "video/fog")
	_volumetric = volumetric
	_update_fog()


## Volumetric fog density for [param visibility_m] of visibility (meteorological table).
static func fog_density(visibility_m: float) -> float:
	var steps: Array[Vector2] = [
		Vector2(0, 0.3),
		Vector2(50, 0.2),
		Vector2(200, 0.1),
		Vector2(500, 0.05),
		Vector2(1000, 0.02),
		Vector2(2000, 0.008),
		Vector2(4000, 0.002),
		Vector2(10000, 0.0),
	]
	for i in range(1, steps.size()):
		if visibility_m < steps[i].x:
			var a := steps[i - 1]
			return remap(visibility_m, a.x, steps[i].x, a.y, steps[i].y)
	return 0.0

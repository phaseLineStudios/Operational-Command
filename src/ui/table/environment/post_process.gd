class_name PostProcess
extends CanvasLayer
## Screen effects over the table: the [Environment]'s tone mapping, adjustments, SSAO, SSR and
## glow, plus vignette, chromatic aberration, sharpening (GeneralPP) and film grain. While the
## player reads something ([method set_reading]) grain, vignette, glow and colour fringes are off
## and the picture is sharper, optionally at full resolution.

@export_group("SSAO")
## Screen-space ambient occlusion.
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "Enable SSAO") var ssao := true

@export_group("SSR")
## Screen-space reflections.
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "Enable SSR") var ssr := true

@export_group("Glow")
## Glow.
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "Enable Glow") var glow := true
## Glow intensity.
@export var glow_intensity := 0.6
## Bloom amount.
@export var glow_bloom := 0.04

@export_group("Adjustments")
## Colour adjustments.
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "Enable Ajdustments") var adjustments := true
## Brightness.
@export var adjustment_brightness := 1.0
## Contrast.
@export var adjustment_contrast := 1.05
## Saturation.
@export var adjustment_saturation := 0.9
## Optional colour lookup table.
@export var lut_texture: Texture

@export_group("Vignette")
## Darkened screen edges.
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "Enable Vignette") var vignette := true
## Vignette strength.
@export_range(0.0, 2.0) var vignette_intensity := 0.35
## Vignette softness.
@export_range(0.0, 1.0) var vignette_softness := 0.5

@export_group("Film Grain")
## Film grain.
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "Enable Film Grain") var film_grain := true
## Amount of grain.
@export_range(0.0, 1.0) var grain_amount := 0.05
## Grain size.
@export_range(0.1, 10.0) var grain_size := 1.0

@export_group("Chromatic Abberation")
## Colour fringes towards the edges.
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "Enable Chromatic Abberation") var ca := true
## Fringe strength.
@export_range(0.0, 5.0) var ca_intensity := 1.25

@export_group("Sharpen")
## Unsharp mask.
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "Enable Sharpen") var sharpen := true
## Sharpening strength.
@export_range(0.0, 3.0) var sharpen_strength := 0.6

@export_group("Read Mode")
## Sharpening while reading (0 keeps the normal value).
@export_range(0.0, 3.0) var read_sharpen_strength := 0.9

var _reading := false
var _saved_video := {}
## The player's graphics settings: effects they turned off stay off.
var _allow: Dictionary[String, bool] = {"ssao": true, "ssr": true, "gi": true, "glow": true}
var _scene_gi := true

@onready var _general: ShaderMaterial = ($GeneralPP as ColorRect).material
@onready var _grain_rect: ColorRect = $FilmGrain
@onready var _grain: ShaderMaterial = _grain_rect.material
@onready var _environment: Environment = (%EnvironmentController as WorldEnvironment).environment


func _ready() -> void:
	add_to_group(SettingsFile.GROUP)
	_scene_gi = _environment.sdfgi_enabled
	apply_settings(SettingsFile.open())


## Take the graphics settings (effects on or off) from [param cfg].
func apply_settings(cfg: ConfigFile) -> void:
	for k in _allow:
		var on: bool = SettingsFile.value(cfg, "video/" + k)
		_allow[k] = on
	_apply()


## Start or stop reading; [param full_res] also renders at the window's full resolution.
func set_reading(on: bool, full_res := true) -> void:
	if on == _reading:
		return
	_reading = on
	if on and full_res:
		_save_video()
	elif not on:
		_restore_video()
	_apply()


func _apply() -> void:
	var e := _environment
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.adjustment_enabled = adjustments
	e.adjustment_brightness = adjustment_brightness
	e.adjustment_contrast = adjustment_contrast
	e.adjustment_saturation = adjustment_saturation
	e.adjustment_color_correction = lut_texture
	e.ssao_enabled = ssao and _allow["ssao"]
	e.ssr_enabled = ssr and _allow["ssr"]
	e.sdfgi_enabled = _scene_gi and _allow["gi"]
	e.glow_enabled = glow and _allow["glow"] and not _reading
	e.glow_intensity = glow_intensity
	e.glow_bloom = glow_bloom
	_grain_rect.visible = film_grain and FilmGrain.strength > 0.0 and not _reading
	_grain.set_shader_parameter("grain_amount", grain_amount * FilmGrain.strength)
	_grain.set_shader_parameter("grain_size", grain_size)
	_general.set_shader_parameter("vignette", vignette and not _reading)
	_general.set_shader_parameter("vignette_intensity", vignette_intensity)
	_general.set_shader_parameter("vignette_softness", vignette_softness)
	_general.set_shader_parameter("chromatic_abberation", ca and not _reading)
	_general.set_shader_parameter("ca_intensity", ca_intensity)
	var read_sharp := _reading and read_sharpen_strength > 0.0
	_general.set_shader_parameter("sharpen", sharpen or read_sharp)
	_general.set_shader_parameter(
		"sharpen_strength", read_sharpen_strength if read_sharp else sharpen_strength
	)


func _save_video() -> void:
	var window := get_window()
	var root := get_tree().root
	_saved_video = {
		"size": window.content_scale_size,
		"mode": root.scaling_3d_mode,
		"scale": root.scaling_3d_scale,
	}
	if window.size.x > 0 and window.size.y > 0:
		window.content_scale_size = window.size
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = 1.0


func _restore_video() -> void:
	if _saved_video.is_empty():
		return
	var root := get_tree().root
	get_window().content_scale_size = _saved_video["size"]
	root.scaling_3d_mode = _saved_video["mode"]
	root.scaling_3d_scale = _saved_video["scale"]
	_saved_video.clear()

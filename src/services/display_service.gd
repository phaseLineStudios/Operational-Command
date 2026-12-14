class_name DisplayService
extends Node
## Renders the game at the player's chosen resolution and render scale (from the settings file)
## whatever the window size, and lowers 3D anti-aliasing when that is many pixels. Applied at
## start and whenever the window changes size.

## The settings file.
const SETTINGS_PATH := "user://settings.cfg"
## The resolutions the settings offer; [code]video/res_index[/code] picks one.
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1366, 768), Vector2i(1280, 720)
]
## From this many rendered pixels 3D anti-aliasing is off.
const NO_MSAA_PX := 3_500_000.0
## From this many it is 2x; below, the project's setting.
const MSAA_2X_PX := 2_000_000.0

var _project_msaa: Viewport.MSAA
var _pending := false


func _ready() -> void:
	_project_msaa = get_tree().root.msaa_3d
	get_window().size_changed.connect(_on_size_changed)
	apply()


## Apply the video settings now (after they changed).
func apply() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	var scale_pct: float = cfg.get_value("video", "scale_pct", 100.0)
	var res_index: int = cfg.get_value("video", "res_index", 0)
	var window := get_window()
	var target: Vector2i = (
		RESOLUTIONS[res_index] if res_index in range(RESOLUTIONS.size()) else window.size
	)
	var content := content_size(window.size, target)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size = content
	var scale := clampf(scale_pct / 100.0, 0.1, 2.0)
	var root := get_tree().root
	root.scaling_3d_mode = (
		Viewport.SCALING_3D_MODE_FSR if scale < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	)
	root.scaling_3d_scale = scale
	root.msaa_3d = msaa_for(float(content.x) * content.y * scale * scale, _project_msaa)


## The size to render at: [param target], shrunk to fit [param window] (never supersampled).
static func content_size(window: Vector2i, target: Vector2i) -> Vector2i:
	if target.x <= 0 or target.y <= 0:
		target = window
	if window.x <= 0 or window.y <= 0:
		return target.max(Vector2i.ONE)
	var s := minf(1.0, minf(float(window.x) / target.x, float(window.y) / target.y))
	return (Vector2(target) * s).round().max(Vector2.ONE) as Vector2i


## 3D anti-aliasing for [param pixels] rendered pixels; [param base] below the thresholds.
static func msaa_for(pixels: float, base: Viewport.MSAA) -> Viewport.MSAA:
	if pixels >= NO_MSAA_PX:
		return Viewport.MSAA_DISABLED
	if pixels >= MSAA_2X_PX:
		return Viewport.MSAA_2X
	return base


## Window changes come in bursts (going fullscreen): apply once they settle.
func _on_size_changed() -> void:
	if _pending:
		return
	_pending = true
	await get_tree().create_timer(0.05).timeout
	_pending = false
	apply()

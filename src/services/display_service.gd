class_name DisplayService
extends Node
## The player's display and graphics settings (autoload [code]Display[/code]): window mode,
## monitor, resolution, vsync and frame cap; the interface drawn sharp at the window's own
## pixels, laid out as at [constant UI_BASE]; 3D rendered at [constant UI_BASE] (fitted in the
## window) times the render scale and scaled up, so a 4K screen costs no more than 1080p;
## anti-aliasing (Auto lowers MSAA when that is many
## pixels), shadows, texture filtering, interface scale, brightness and gamma, the frame-rate
## counter and film grain. Applied at start and from the settings screen; the render size
## again when the window resizes.
## Environment effects (SSAO, reflections, GI, fog, glow) are applied by the table's PostProcess.

## Resolutions offered besides the monitor's own, when they fit on it.
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(3840, 2160),
	Vector2i(2560, 1440),
	Vector2i(1920, 1200),
	Vector2i(1920, 1080),
	Vector2i(1680, 1050),
	Vector2i(1600, 900),
	Vector2i(1440, 900),
	Vector2i(1366, 768),
	Vector2i(1280, 800),
	Vector2i(1280, 720),
]
## The size the interface is laid out at; other resolutions scale it to match.
const UI_BASE := Vector2(1920, 1080)
## From this many rendered pixels Auto anti-aliasing is off.
const NO_MSAA_PX := 3_500_000.0
## From this many it is 2x; below, the project's setting.
const MSAA_2X_PX := 2_000_000.0
## Shadow atlas size per shadow quality (Low, Medium, High).
const SHADOW_ATLAS: Array[int] = [1024, 2048, 4096]
const _SHADOW_FILTER: Array[RenderingServer.ShadowQuality] = [
	RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
]
const _MODES: Array[Window.Mode] = [
	Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN
]

var _cfg := ConfigFile.new()
var _project_msaa: Viewport.MSAA
var _project_ssaa: Viewport.ScreenSpaceAA
var _pending := false
var _adjust := ColorRect.new()
var _fps := Label.new()


func _ready() -> void:
	add_to_group(SettingsFile.GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_project_msaa = get_tree().root.msaa_3d
	_project_ssaa = get_tree().root.screen_space_aa
	_build_overlays()
	get_window().size_changed.connect(_on_size_changed)
	apply_settings(SettingsFile.open())


func _process(_delta: float) -> void:
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()


## Resolutions to offer on monitor [param screen]: its own first, then smaller common ones.
static func resolutions(screen: int) -> Array[Vector2i]:
	var native := DisplayServer.screen_get_size(screen)
	var out: Array[Vector2i] = []
	if native.x > 0:
		out.append(native)
	for r in RESOLUTIONS:
		if r != native and (native.x <= 0 or (r.x <= native.x and r.y <= native.y)):
			out.append(r)
	return out


## Parse a [code]video/resolution[/code] value ("1920x1080"); zero for none (the monitor's).
static func parse_resolution(text: String) -> Vector2i:
	var parts := text.split("x")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i.ZERO
	return Vector2i(parts[0].to_int(), parts[1].to_int())


## Put the display and graphics settings in [param cfg] into effect.
func apply_settings(cfg: ConfigFile) -> void:
	_cfg = cfg
	var fps: float = SettingsFile.value(cfg, "video/fps_cap")
	Engine.max_fps = roundi(fps)
	var grain: float = SettingsFile.value(cfg, "video/film_grain")
	FilmGrain.strength = grain / 100.0
	_apply_screen(cfg)
	_apply_graphics(cfg)
	if DisplayServer.get_name() != "headless":
		_apply_window(cfg)
	_apply_render()


## The size to render at: [param target], shrunk to fit [param window] (never supersampled).
static func content_size(window: Vector2i, target: Vector2i) -> Vector2i:
	if target.x <= 0 or target.y <= 0:
		target = window
	if window.x <= 0 or window.y <= 0:
		return target.max(Vector2i.ONE)
	var s := minf(1.0, minf(float(window.x) / target.x, float(window.y) / target.y))
	return (Vector2(target) * s).round().max(Vector2.ONE) as Vector2i


## How much of [param window]'s pixels 3D renders at: [constant UI_BASE] fitted in the window
## (never more than the window), times the player's render [param scale].
static func render_scale(window: Vector2i, scale: float) -> float:
	var fit := minf(window.x / UI_BASE.x, window.y / UI_BASE.y)
	return scale / maxf(fit, 1.0)


## The interface's scale at render size [param content]: laid out as at [constant UI_BASE]
## (by the shorter fit, so wide screens keep the height), times the player's [param ui_scale].
static func ui_factor(content: Vector2i, ui_scale: float) -> float:
	var fit := minf(content.x / UI_BASE.x, content.y / UI_BASE.y)
	return maxf(fit * ui_scale, 0.1)


## Auto 3D anti-aliasing for [param pixels] rendered pixels; [param base] below the
## thresholds. None when the 3D is [param upscaled]: the upscale softens edges as much, and
## SMAA is cheaper.
static func msaa_for(pixels: float, base: Viewport.MSAA, upscaled := false) -> Viewport.MSAA:
	if upscaled or pixels >= NO_MSAA_PX:
		return Viewport.MSAA_DISABLED
	if pixels >= MSAA_2X_PX:
		return Viewport.MSAA_2X
	return base


func _apply_window(cfg: ConfigFile) -> void:
	var window := get_window()
	var monitor: int = SettingsFile.value(cfg, "video/monitor")
	if monitor in range(DisplayServer.get_screen_count()) and window.current_screen != monitor:
		window.current_screen = monitor
	var mode: int = SettingsFile.value(cfg, "video/mode")
	window.mode = _MODES[clampi(mode, 0, _MODES.size() - 1)]
	var res_text: String = SettingsFile.value(cfg, "video/resolution")
	var res := parse_resolution(res_text)
	if window.mode == Window.MODE_WINDOWED and res != Vector2i.ZERO:
		window.size = res.min(DisplayServer.screen_get_usable_rect(window.current_screen).size)
	var vsync: bool = SettingsFile.value(cfg, "video/vsync")
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)


func _apply_graphics(cfg: ConfigFile) -> void:
	var root := get_tree().root
	var shadows: int = SettingsFile.value(cfg, "video/shadows")
	shadows = clampi(shadows, 0, SHADOW_ATLAS.size() - 1)
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_ATLAS[shadows], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(_SHADOW_FILTER[shadows])
	RenderingServer.positional_soft_shadow_filter_set_quality(_SHADOW_FILTER[shadows])
	root.positional_shadow_atlas_size = SHADOW_ATLAS[shadows]
	var aniso: int = SettingsFile.value(cfg, "video/anisotropic")
	root.anisotropic_filtering_level = clampi(aniso, 0, 4) as Viewport.AnisotropicFiltering


# render size, scale and anti-aliasing: these depend on the window's size too
func _apply_render() -> void:
	var window := get_window()
	var target_text: String = SettingsFile.value(_cfg, "video/resolution")
	var target := parse_resolution(target_text)
	if target == Vector2i.ZERO:
		target = DisplayServer.screen_get_size(window.current_screen)
	var content := content_size(window.size, target)
	# canvas items: 2D (text above all) draws at the window's pixels; only 3D follows content
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size = content
	var ui_scale: float = SettingsFile.value(_cfg, "video/ui_scale")
	window.content_scale_factor = ui_factor(content, ui_scale)
	var scale_pct: float = SettingsFile.value(_cfg, "video/scale_pct")
	var scale := clampf(scale_pct / 100.0, 0.1, 2.0)
	var root := get_tree().root
	var scale_3d := render_scale(window.size, scale)
	root.scaling_3d_mode = (
		Viewport.SCALING_3D_MODE_FSR if scale_3d < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	)
	root.scaling_3d_scale = scale_3d
	var pixels := float(window.size.x) * window.size.y * scale_3d * scale_3d
	var aa: int = SettingsFile.value(_cfg, "video/aa")
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	root.use_taa = false
	match aa:
		0:  # Auto
			root.msaa_3d = msaa_for(pixels, _project_msaa, scale_3d < 0.999)
			root.screen_space_aa = _project_ssaa
		2:
			root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		3:
			root.msaa_3d = Viewport.MSAA_2X
		4:
			root.msaa_3d = Viewport.MSAA_4X
		5:
			root.use_taa = true


func _apply_screen(cfg: ConfigFile) -> void:
	var brightness: float = SettingsFile.value(cfg, "video/brightness")
	var gamma: float = SettingsFile.value(cfg, "video/gamma")
	var material := _adjust.material as ShaderMaterial
	material.set_shader_parameter("brightness", brightness / 100.0)
	material.set_shader_parameter("gamma", gamma / 100.0)
	_adjust.visible = not (is_equal_approx(brightness, 100.0) and is_equal_approx(gamma, 100.0))
	var show_fps: bool = SettingsFile.value(cfg, "video/show_fps")
	_fps.visible = show_fps


# brightness / gamma over everything (above the CRT layer), and the frame-rate counter
func _build_overlays() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_adjust.material = ShaderMaterial.new()
	(_adjust.material as ShaderMaterial).shader = preload("res://ui/crt/screen_adjust.gdshader")
	_adjust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_adjust.set_anchors_preset(Control.PRESET_FULL_RECT)
	_adjust.visible = false
	layer.add_child(_adjust)
	_fps.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps.position = Vector2(-120, 8)
	_fps.size = Vector2(110, 20)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps.visible = false
	layer.add_child(_fps)


## Window changes come in bursts (going fullscreen): apply once they settle.
func _on_size_changed() -> void:
	if _pending:
		return
	_pending = true
	await get_tree().create_timer(0.05).timeout
	_pending = false
	_apply_render()

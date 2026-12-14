class_name MetricsDisplay
extends PanelContainer
## Frame rate and frame times in a corner: compact (FPS and frame time) or detailed (frame
## number; total, CPU and GPU times with average, best, worst and last; graphs; hardware and
## render settings).

## How much it shows.
enum Style { HIDDEN, COMPACT, DETAILED }

## Graph size in pixels.
const GRAPH_SIZE := Vector2(150, 25)
## Graph range in frames per second.
const GRAPH_FPS := Vector2(10, 160)

## How much it shows.
var style := Style.HIDDEN:
	set(v):
		style = v
		visible = v != Style.HIDDEN
		for c: Control in _detail:
			c.visible = v == Style.DETAILED
		if v == Style.DETAILED:
			_info.text = "%s\n\n%s" % [hardware_text(), settings_text(get_viewport())]
## FPS and total, CPU and GPU frame times, newest last.
var history: Dictionary[String, FrameHistory] = {
	"FPS": FrameHistory.new(),
	"Total": FrameHistory.new(),
	"CPU": FrameHistory.new(),
	"GPU": FrameHistory.new(),
}
var _summary := Label.new()
var _table := Label.new()
var _graphs := Control.new()
var _info := Label.new()
var _detail: Array[Control] = [_table, _graphs, _info]
var _last_tick := 0
var _gradient := Gradient.new()


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gradient.set_color(0, Color8(239, 68, 68))
	_gradient.set_color(1, Color8(56, 189, 248))
	_gradient.add_point(0.333, Color8(250, 204, 21))
	_gradient.add_point(0.667, Color8(128, 226, 95))
	var box := VBoxContainer.new()
	add_child(box)
	for label: Label in [_summary, _table, _info]:
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_constant_override("outline_size", 4)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_font_size_override("font_size", 11)
	_graphs.custom_minimum_size = Vector2(GRAPH_SIZE.x + 40, (GRAPH_SIZE.y + 4) * 4)
	_graphs.draw.connect(_draw_graphs)
	for c: Control in [_summary, _table, _graphs, _info]:
		box.add_child(c)


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	style = style


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var total := (now - _last_tick) * 0.001
	_last_tick = now
	if not visible:
		return
	var rid := get_viewport().get_viewport_rid()
	history["FPS"].push(Engine.get_frames_per_second())
	history["Total"].push(total)
	history["CPU"].push(
		(
			RenderingServer.viewport_get_measured_render_time_cpu(rid)
			+ RenderingServer.get_frame_setup_time_cpu()
		)
	)
	history["GPU"].push(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	var fps := history["FPS"].last()
	_summary.text = "%d FPS\n%.2f ms" % [fps, history["Total"].average()]
	_summary.modulate = _color(fps)
	if style == Style.DETAILED:
		_summary.text += "\nFrame %d" % Engine.get_frames_drawn()
		_table.text = table_text(history)
		_graphs.queue_redraw()


## Average, best, worst and last of the total, CPU and GPU times in [param h], as a text table.
static func table_text(h: Dictionary[String, FrameHistory]) -> String:
	var lines := PackedStringArray(["ms      Avg    Best   Worst  Last"])
	for key: String in ["Total", "CPU", "GPU"]:
		var f := h[key]
		lines.append(
			"%-6s %6.2f %6.2f %6.2f %6.2f" % [key, f.average(), f.lowest(), f.highest(), f.last()]
		)
	return "\n".join(lines)


## The processor, system, graphics API and graphics card.
static func hardware_text() -> String:
	var build := (
		"editor" if OS.has_feature("editor") else ("debug" if OS.is_debug_build() else "release")
	)
	var driver := OS.get_video_adapter_driver_info()
	return (
		"%s, %d threads\n%s (%s), %s %s\n%s %s, %s"
		% [
			OS.get_processor_name().replace("(R)", "").replace("(TM)", ""),
			OS.get_processor_count(),
			OS.get_name(),
			build,
			ProjectSettings.get_setting_with_override("rendering/rendering_device/driver"),
			RenderingServer.get_video_adapter_api_version(),
			RenderingServer.get_video_adapter_vendor(),
			RenderingServer.get_video_adapter_name(),
			driver[1] if driver.size() >= 2 else "(unknown driver)",
		]
	)


## The game version, window and render size, and the expensive render settings in use.
static func settings_text(viewport: Viewport) -> String:
	var lines := PackedStringArray()
	lines.append("Version %s" % ProjectSettings.get_setting("application/config/version", "?"))
	var window := DisplayServer.window_get_size()
	lines.append(
		"Window %d×%d, render scale %.2f" % [window.x, window.y, viewport.scaling_3d_scale]
	)
	if viewport.msaa_3d != Viewport.MSAA_DISABLED:
		lines.append("3D MSAA %d×" % (1 << viewport.msaa_3d))
	var camera := viewport.get_camera_3d()
	var env := camera.get_world_3d().environment if camera and camera.get_world_3d() else null
	if env:
		for feature: String in ["ssr", "ssao", "ssil", "sdfgi", "glow", "volumetric_fog"]:
			if env.get(feature + "_enabled"):
				lines.append("%s on" % feature.to_upper().replace("_", " "))
	return "\n".join(lines)


func _color(fps: float) -> Color:
	return _gradient.sample(
		inverse_lerp(GRAPH_FPS.x, GRAPH_FPS.y, clampf(fps, GRAPH_FPS.x, GRAPH_FPS.y))
	)


func _draw_graphs() -> void:
	var font := get_theme_default_font()
	var y := 0.0
	for key: String in history:
		var f := history[key]
		var line := PackedVector2Array()
		for i in f.values.size():
			var v := f.values[i] if key == "FPS" else 1000.0 / maxf(f.values[i], 0.001)
			var t := inverse_lerp(GRAPH_FPS.x, GRAPH_FPS.y, clampf(v, GRAPH_FPS.x, GRAPH_FPS.y))
			line.append(
				Vector2(40 + i * GRAPH_SIZE.x / FrameHistory.SIZE, y + GRAPH_SIZE.y * (1 - t))
			)
		_graphs.draw_rect(Rect2(40, y, GRAPH_SIZE.x, GRAPH_SIZE.y), Color(0, 0, 0, 0.4))
		if line.size() > 1:
			var avg := f.average() if key == "FPS" else 1000.0 / maxf(f.average(), 0.001)
			_graphs.draw_polyline(line, _color(avg))
		_graphs.draw_string(font, Vector2(0, y + 16), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		y += GRAPH_SIZE.y + 4

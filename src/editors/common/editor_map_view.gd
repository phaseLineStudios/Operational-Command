class_name EditorMapView
extends Control
## A [TerrainMap] to work on: middle-drag pans, the wheel zooms at the mouse. Other mouse input
## over it goes out as [signal map_input] with the terrain position; tools draw their previews
## on [member overlay] (terrain metres, drawn when [signal draw_overlay] fires).
##
## The map renders into a texture only when it changes ([method refresh]), and smaller copies
## are averaged from it on the GPU (each half the last, like mipmaps); the sheet blends the two
## nearest the zoom, so thin lines and print dots fade evenly. Panning and zooming move that
## picture, so they cost next to nothing. Zoomed in closer
## than the sharp one holds (large maps), the part in view is rendered again at screen
## resolution once the view settles.

## A mouse event at terrain position [param pos_m] (metres from the map's top-left corner).
signal map_input(event: InputEvent, pos_m: Vector2)
## Draw previews on [param canvas] in terrain metres.
signal draw_overlay(canvas: Control)

const MAP_SCENE := preload("res://ui/map/terrain_map.tscn")
const LEVELS_SHADER := preload("res://editors/common/map_levels.gdshader")
## Closest zoom: screen px per map px (map px are terrain metres).
const MAX_ZOOM := 6.0
## Zoom change per wheel step.
const ZOOM_STEP := 1.25
## How fast the zoom eases to where the wheel sent it (higher is quicker).
const ZOOM_EASE := 18.0
## Most texture px per map px (sharpness when zoomed in).
const MAX_OVERSAMPLE := 2.0
## Largest picture, in px (memory), and largest side.
const MAX_PIXELS := 32_000_000
const MAX_SIDE_PX := 8192
## The smallest picture's longest side, in px.
const MIN_SIDE_PX := 256
## Seconds the view must rest before the part in view is rendered sharp.
const DETAIL_DELAY_S := 0.12

## The map shown.
var map: TerrainMap
## Where tools draw, over the terrain area of the map.
var overlay: Control

var _viewport := SubViewport.new()
# The map rendered at full size, then averaged to half, quarter ... Each smaller one holds the
# one before it, so the engine renders them largest first.
var _levels: Array[SubViewport] = []
var _oversample := 1.0
# Holds the picture and the overlay; moved and scaled to pan and zoom (in map px).
var _canvas := Control.new()
var _sheet := TextureRect.new()
# The part in view at screen resolution, over the sheet, when zoomed past the sharp picture.
var _detail := SubViewport.new()
var _detail_rect := TextureRect.new()
var _detail_timer := Timer.new()
var _panning := false
var _zoom_to := 1.0
var _zoom_at := Vector2.ZERO


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_CLICK
	_viewport.disable_3d = true
	_viewport.msaa_2d = Viewport.MSAA_2X  # the large one: its pixels are smaller than the screen's
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	map = MAP_SCENE.instantiate()
	_viewport.add_child(map)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sheet.stretch_mode = TextureRect.STRETCH_SCALE
	_sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sheet.material = ShaderMaterial.new()
	(_sheet.material as ShaderMaterial).shader = LEVELS_SHADER
	_canvas.add_child(_sheet)
	_detail.disable_3d = true
	_detail.msaa_2d = Viewport.MSAA_4X
	_detail.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_detail.world_2d = _viewport.world_2d  # draws the same map
	add_child(_detail)
	_detail_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_detail_rect.texture = _detail.get_texture()
	_detail_rect.visible = false
	_canvas.add_child(_detail_rect)
	_detail_timer.one_shot = true
	_detail_timer.wait_time = DETAIL_DELAY_S
	_detail_timer.timeout.connect(_render_detail)
	add_child(_detail_timer)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(overlay)
	_ignore_mouse(map)
	overlay.draw.connect(func() -> void: draw_overlay.emit(overlay))
	set_process(false)


## Show [param model] and fit it into the view.
func show_terrain(model: TerrainModel) -> void:
	map.show_terrain(model)
	var logical := map.size.ceil()
	_oversample = minf(
		MAX_OVERSAMPLE,
		minf(
			sqrt(MAX_PIXELS / maxf(logical.x * logical.y, 1.0)),
			MAX_SIDE_PX / maxf(logical.x, logical.y)
		)
	)
	_viewport.reparent(self)  # out of the old chain before it goes
	if _levels.size() > 1:
		_levels[-1].queue_free()
	_levels = [_viewport]
	_viewport.size = Vector2i((logical * _oversample).round().max(Vector2.ONE))
	_viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE * _oversample)
	while maxi(_levels[-1].size.x, _levels[-1].size.y) > MIN_SIDE_PX:
		var bigger := _levels[-1]
		var smaller := SubViewport.new()
		smaller.disable_3d = true
		smaller.transparent_bg = true
		smaller.render_target_update_mode = SubViewport.UPDATE_DISABLED
		smaller.size = Vector2i((Vector2(bigger.size) * 0.5).ceil())
		var half := TextureRect.new()
		half.texture = bigger.get_texture()
		half.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		half.stretch_mode = TextureRect.STRETCH_SCALE
		half.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # half size: averages 2 x 2 px
		half.size = smaller.size
		smaller.add_child(half)
		bigger.reparent(smaller)  # a viewport inside another renders first
		add_child(smaller)
		_levels.append(smaller)
	_sheet.size = map.size
	overlay.position = map.terrain_origin
	overlay.size = model.size_m() if model else Vector2.ZERO
	refresh()
	fit.call_deferred()


## Show [param drawings] on the map.
func show_drawings(drawings: Array[ScenarioDrawing]) -> void:
	map.show_drawings(drawings)
	_render()


## Zoom and centre so the whole map sheet is in view.
func fit() -> void:
	var sheet := map.size
	if sheet.x <= 0.0 or sheet.y <= 0.0 or size.x <= 0.0:
		return
	var zoom := minf(size.x / sheet.x, size.y / sheet.y) * 0.95
	_zoom_to = zoom
	set_process(false)
	_canvas.scale = Vector2.ONE * zoom
	_canvas.position = ((size - sheet * zoom) * 0.5).round()
	_pick_level()
	_detail_timer.start()


## Redraw everything after the terrain changed (refresh the model first); with [param only]
## just those map layers (see [method TerrainMap.refresh]).
func refresh(only: Array[StringName] = []) -> void:
	map.refresh(only)
	overlay.queue_redraw()
	_render()


## Redraw only the tool previews.
func redraw_overlay() -> void:
	overlay.queue_redraw()


## The terrain position under [param local_pos] (a position in this view).
func to_terrain(local_pos: Vector2) -> Vector2:
	return map.map_to_terrain((local_pos - _canvas.position) / _canvas.scale.x)


## Terrain metres one screen pixel covers at the current zoom (for pick distances).
func metres_per_pixel() -> float:
	return 1.0 / _canvas.scale.x


## Zoom by [param factor] keeping the view point [param at] where it is (eased).
func zoom_at(at: Vector2, factor: float) -> void:
	_zoom_to = clampf(_zoom_to * factor, _min_zoom(), MAX_ZOOM)
	_zoom_at = at
	set_process(true)


func _process(delta: float) -> void:
	var zoom := _canvas.scale.x
	var next := lerpf(zoom, _zoom_to, 1.0 - exp(-ZOOM_EASE * delta))
	if absf(next - _zoom_to) < _zoom_to * 0.002:
		next = _zoom_to
		set_process(false)
	_canvas.position = _zoom_at - (_zoom_at - _canvas.position) * (next / zoom)
	_canvas.scale = Vector2.ONE * next
	_pick_level()
	_detail_timer.start()
	redraw_overlay()  # previews keep a constant screen width


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if not (mb or motion):
		return  # keys go on to the editor (shortcuts, tool keys) even while the map has focus
	if mb and mb.button_index == MOUSE_BUTTON_MIDDLE:
		_panning = mb.pressed
	elif mb and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom_at(mb.position, pow(ZOOM_STEP, mb.factor if mb.factor > 0.0 else 1.0))
	elif mb and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom_at(mb.position, 1.0 / pow(ZOOM_STEP, mb.factor if mb.factor > 0.0 else 1.0))
	elif motion and _panning:
		_canvas.position += motion.relative
		_zoom_at += motion.relative  # an easing zoom stays on the same map point
		_detail_timer.start()
	elif mb or motion:
		var pos := mb.position if mb else motion.position
		map_input.emit(event, to_terrain(pos))
		return
	accept_event()


# Zoomed out no further than the whole sheet at a third of the view.
func _min_zoom() -> float:
	var sheet := map.size
	if sheet.x <= 0.0 or sheet.y <= 0.0:
		return 0.01
	return minf(size.x / sheet.x, size.y / sheet.y) / 3.0


# Render the map once now, at every size.
func _render() -> void:
	for vp in _levels:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_pick_level()
	_render_detail()


# When the sharp picture is coarser than the screen, render the part in view at the zoom.
func _render_detail() -> void:
	var zoom := _canvas.scale.x
	if _levels.is_empty() or zoom <= _oversample * 1.05:
		_detail_rect.visible = false
		return
	var seen := Rect2(-_canvas.position / zoom, size / zoom).intersection(
		Rect2(Vector2.ZERO, map.size)
	)
	if seen.size.x <= 0.0 or seen.size.y <= 0.0:
		_detail_rect.visible = false
		return
	_detail.size = Vector2i((seen.size * zoom).ceil())
	_detail.canvas_transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, -seen.position * zoom)
	_detail.render_target_update_mode = SubViewport.UPDATE_ONCE
	_detail_rect.position = seen.position
	_detail_rect.size = Vector2(_detail.size) / zoom
	_detail_rect.visible = true


# Blend the two pictures nearest this zoom: the one with one to two pixels per screen pixel and
# the next smaller.
func _pick_level() -> void:
	if _levels.is_empty():
		return
	var lod := clampf(log(_oversample / _canvas.scale.x) / log(2.0), 0.0, _levels.size() - 1)
	var k := mini(floori(lod), _levels.size() - 1)
	var material := _sheet.material as ShaderMaterial
	_sheet.texture = _levels[k].get_texture()
	material.set_shader_parameter("fine", _sheet.texture)
	material.set_shader_parameter("coarse", _levels[mini(k + 1, _levels.size() - 1)].get_texture())
	material.set_shader_parameter("blend", lod - k)


static func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)

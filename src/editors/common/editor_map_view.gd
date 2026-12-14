class_name EditorMapView
extends Control
## A [TerrainMap] to work on: middle-drag pans, the wheel zooms at the mouse. Other mouse input
## over it goes out as [signal map_input] with the terrain position; tools draw their previews
## on [member overlay] (terrain metres, drawn when [signal draw_overlay] fires).

## A mouse event at terrain position [param pos_m] (metres from the map's top-left corner).
signal map_input(event: InputEvent, pos_m: Vector2)
## Draw previews on [param canvas] in terrain metres.
signal draw_overlay(canvas: Control)

const MAP_SCENE := preload("res://ui/map/terrain_map.tscn")
const MIN_ZOOM := 0.05
const MAX_ZOOM := 4.0
## Zoom change per wheel step.
const ZOOM_STEP := 1.15

## The map shown.
var map: TerrainMap
## Where tools draw, over the terrain area of the map.
var overlay: Control
var _panning := false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_CLICK
	map = MAP_SCENE.instantiate()
	add_child(map)
	overlay = Control.new()
	map.add_child(overlay)
	_ignore_mouse(map)
	overlay.draw.connect(func() -> void: draw_overlay.emit(overlay))


## Show [param model] and fit it into the view.
func show_terrain(model: TerrainModel) -> void:
	map.show_terrain(model)
	overlay.position = map.terrain_origin
	overlay.size = model.size_m() if model else Vector2.ZERO
	fit.call_deferred()


## Zoom and centre so the whole map sheet is in view.
func fit() -> void:
	var sheet := map.size
	if sheet.x <= 0.0 or sheet.y <= 0.0 or size.x <= 0.0:
		return
	var zoom := clampf(minf(size.x / sheet.x, size.y / sheet.y) * 0.95, MIN_ZOOM, MAX_ZOOM)
	map.scale = Vector2.ONE * zoom
	map.position = ((size - sheet * zoom) * 0.5).round()


## Redraw everything after the terrain changed (refresh the model first).
func refresh() -> void:
	map.refresh()
	overlay.queue_redraw()


## Redraw only the tool previews.
func redraw_overlay() -> void:
	overlay.queue_redraw()


## The terrain position under [param local_pos] (a position in this view).
func to_terrain(local_pos: Vector2) -> Vector2:
	return map.map_to_terrain((local_pos - map.position) / map.scale.x)


## Terrain metres one screen pixel covers at the current zoom (for pick distances).
func metres_per_pixel() -> float:
	return 1.0 / map.scale.x


## Zoom by [param factor] keeping the view point [param at] where it is.
func zoom_at(at: Vector2, factor: float) -> void:
	var zoom := clampf(map.scale.x * factor, MIN_ZOOM, MAX_ZOOM)
	map.position = at - (at - map.position) * (zoom / map.scale.x)
	map.scale = Vector2.ONE * zoom


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if mb and mb.button_index == MOUSE_BUTTON_MIDDLE:
		_panning = mb.pressed
	elif mb and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom_at(mb.position, ZOOM_STEP)
	elif mb and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom_at(mb.position, 1.0 / ZOOM_STEP)
	elif motion and _panning:
		map.position += motion.relative
	elif mb or motion:
		var pos := mb.position if mb else motion.position
		map_input.emit(event, to_terrain(pos))
		return
	accept_event()


static func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)

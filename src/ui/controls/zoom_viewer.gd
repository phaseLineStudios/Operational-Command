class_name ZoomViewer
extends ColorRect
## A page (picture or document) over the screen: the wheel zooms at the mouse, dragging moves
## it; Esc, a right-click or a click beside the page closes the viewer, which frees itself.

const MIN_ZOOM := 0.5
const MAX_ZOOM := 4.0
## Zoom change per wheel step.
const ZOOM_STEP := 1.15

## The page shown; its own input is ignored, the viewer handles it.
var page: Control
var _dragged := false


func _init(p_page: Control) -> void:
	page = p_page
	color = Color(0, 0, 0, 0.75)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)


func _ready() -> void:
	await get_tree().process_frame
	page.position = (size - page.size) / 2.0


## Zoom by [param factor] keeping [param point] (viewer coordinates) where it is.
func zoom_at(point: Vector2, factor: float) -> void:
	var zoom := clampf(page.scale.x * factor, MIN_ZOOM, MAX_ZOOM)
	page.position = point - (point - page.position) * (zoom / page.scale.x)
	page.scale = Vector2.ONE * zoom


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if motion and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		page.position += motion.relative
		_dragged = true
	elif mb and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom_at(mb.position, ZOOM_STEP)
	elif mb and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom_at(mb.position, 1.0 / ZOOM_STEP)
	elif mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		queue_free()
	elif mb and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
		var on_page := Rect2(page.position, page.size * page.scale).has_point(mb.position)
		if not _dragged and not on_page:
			queue_free()
		_dragged = false
	accept_event()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()

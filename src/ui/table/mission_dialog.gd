class_name MissionDialog
extends Control
## A message from a mission script, with an OK button. It can point a line at something: a
## spot on the map or an item on the table. Drag it by its top bar.

## The player closed it.
signal closed

## Colour of the dot at the point.
@export var point_color := Color(1.0, 0.722, 0.302, 0.95)
## Colour of the line to the point.
@export var line_color := Color(1.0, 0.722, 0.302, 0.8)

## Screen point the line goes to, asked every frame; INF for no line.
var _point := Callable()
var _dragging := false
var _drag_offset := Vector2.ZERO

@onready var _text: RichTextLabel = %DialogText
@onready var _ok: Button = %OkButton
@onready var _lines: Control = $LineOverlay
@onready var _center: CenterContainer = $CenterContainer
@onready var _panel: Control = $CenterContainer/DialogPanel


func _ready() -> void:
	visible = false
	_ok.pressed.connect(_close)
	_lines.draw.connect(_draw_line)
	(%DragBar as Control).gui_input.connect(_on_drag_bar_input)


## Show [param text] (BBCode), centred; [param point] gives the screen point to draw a line to
## (INF for none), or is empty.
func open(text: String, point := Callable()) -> void:
	_text.text = text
	_point = point
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = true
	if not get_viewport().gui_get_focus_owner() is LineEdit:  # don't eat an order being typed
		_ok.grab_focus()


func _process(_delta: float) -> void:
	if visible and _point.is_valid():
		_lines.queue_redraw()


## Take it off the screen without telling anyone (the mission closed it itself).
func dismiss() -> void:
	visible = false
	_point = Callable()


func _close() -> void:
	dismiss()
	closed.emit()


func _draw_line() -> void:
	if not visible or not _point.is_valid():
		return
	var to: Vector2 = _point.call()
	if not to.is_finite():
		return
	var box := _panel.get_global_rect()
	_lines.draw_line(edge_toward(box, to), to, line_color, 2.0)
	_lines.draw_circle(to, 5.0, point_color)


## Where the line from [param box]'s centre to [param to] leaves the box (the centre if [param
## to] is inside).
static func edge_toward(box: Rect2, to: Vector2) -> Vector2:
	var c := box.get_center()
	var d := to - c
	if box.has_point(to) or d.is_zero_approx():
		return c
	var t := minf(
		INF if is_zero_approx(d.x) else box.size.x * 0.5 / absf(d.x),
		INF if is_zero_approx(d.y) else box.size.y * 0.5 / absf(d.y)
	)
	return c + d * t


func _on_drag_bar_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		_dragging = mb.pressed
		_drag_offset = _center.global_position - get_global_mouse_position()
	elif event is InputEventMouseMotion and _dragging:
		_center.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_center.global_position = get_global_mouse_position() + _drag_offset

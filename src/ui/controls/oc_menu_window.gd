@tool
class_name OCMenuWindow
extends Control
## A dialog in the house style: title bar to drag it by, a close button, and OK / Cancel.

## The OK button was pressed.
signal ok_pressed
## The Cancel button was pressed.
signal cancel_pressed
## The close button in the title bar was pressed.
signal close_pressed

## Title shown in the title bar.
@export var window_title: String = "":
	set(v):
		window_title = v
		if is_node_ready():
			(%Title as Label).text = v

var _drag_from := Vector2.INF


func _ready() -> void:
	(%Title as Label).text = window_title
	if Engine.is_editor_hint():
		return
	(%CloseButton as Button).pressed.connect(close_pressed.emit)
	(%CancelButton as Button).pressed.connect(cancel_pressed.emit)
	(%OkButton as Button).pressed.connect(ok_pressed.emit)
	(%DragBar as Control).gui_input.connect(_on_drag_bar_input)


## Show the dialog where it is.
func popup() -> void:
	visible = true
	move_to_front()


## Show the dialog in the middle of its parent (or the viewport).
func popup_centered() -> void:
	popup()
	var box := size
	if box == Vector2.ZERO:  # the panel inside grows with its contents; the root has no size
		var panel := $DialogPanel as Control
		box = panel.size.max(panel.get_combined_minimum_size()).max(custom_minimum_size)
	position = ((_reference_size() - box) * 0.5).round()


## Show the dialog in the middle, [param ratio] of its parent's size.
func popup_centered_ratio(ratio := 0.75) -> void:
	popup()
	size = _reference_size() * clampf(ratio, 0.0, 1.0)
	position = ((_reference_size() - size) * 0.5).round()


func _on_drag_bar_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		_drag_from = get_global_mouse_position() - global_position if mb.pressed else Vector2.INF
		accept_event()
	elif event is InputEventMouseMotion and _drag_from.is_finite():
		global_position = (get_global_mouse_position() - _drag_from).round()
		accept_event()


func _reference_size() -> Vector2:
	var parent := get_parent() as Control
	return parent.size if parent else get_viewport_rect().size

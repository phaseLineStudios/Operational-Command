class_name OCMenuItemList
extends ItemList
## A list in the house style: sounds when the mouse moves onto an item and when one is clicked.

@export var sounds := UiSounds.new()

var _hovered := -1


func _ready() -> void:
	item_clicked.connect(
		func(i: int, _at: Vector2, button: int) -> void:
			if button == MOUSE_BUTTON_LEFT:
				sounds.play_click(is_item_disabled(i))
	)
	mouse_exited.connect(func() -> void: _hovered = -1)


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion == null:
		return
	var i := get_item_at_position(motion.position, true)
	if i != _hovered and i >= 0:
		sounds.play_hover(is_item_disabled(i))
	_hovered = i

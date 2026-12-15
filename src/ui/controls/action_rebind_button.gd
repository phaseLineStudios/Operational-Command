class_name ActionRebindButton
extends Button
## Shows an input action's key; click it, then press a key or mouse button to rebind (Esc
## clears it).

## The action shown.
@export var action: StringName = &"":
	set(v):
		action = v
		refresh()

var _capturing := false


func _ready() -> void:
	pressed.connect(_begin)
	refresh()


## Show the current binding.
func refresh() -> void:
	if _capturing:
		return
	text = "(unbound)"
	if InputMap.has_action(action) and not InputMap.action_get_events(action).is_empty():
		text = InputMap.action_get_events(action)[0].as_text().replace(" - Physical", "")


func _begin() -> void:
	_capturing = true
	text = "Press a key… (Esc to clear)"


func _input(event: InputEvent) -> void:
	if not _capturing or not event.is_pressed() or event is InputEventMouseMotion:
		return
	var key := event as InputEventKey
	InputMap.action_erase_events(action)
	if key == null or key.keycode != KEY_ESCAPE:
		InputMap.action_add_event(action, event)
	_capturing = false
	refresh()
	get_viewport().set_input_as_handled()

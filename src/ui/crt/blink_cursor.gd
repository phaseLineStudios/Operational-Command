class_name BlinkCursor
extends Label
## A terminal's blinking block cursor.

## Seconds per on or off.
@export var period := 0.53


func _ready() -> void:
	if text == "":
		text = "_"
	var t := create_tween().set_loops()
	t.tween_callback(func() -> void: self_modulate.a = 0.0).set_delay(period)
	t.tween_callback(func() -> void: self_modulate.a = 1.0).set_delay(period)

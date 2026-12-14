class_name ScenarioTool
extends RefCounted
## A tool of the [ScenarioEditor] that takes over the mouse on the map until it is put down.

## The tool is done (placed its one thing) or was cancelled.
signal finished

## Mouse and key help for the bottom bar.
var hints := PackedStringArray(["RMB / Esc - Cancel"])
var editor: ScenarioEditor
## Last mouse position over the map, terrain metres.
var mouse_m := Vector2.INF


func _init(p_editor: ScenarioEditor) -> void:
	editor = p_editor


## Handle a mouse event at [param pos_m]; true if used.
func mouse(event: InputEvent, pos_m: Vector2) -> bool:
	mouse_m = pos_m
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		finished.emit()
		return true
	return false


## Handle a key press; true if used.
func key(event: InputEventKey) -> bool:
	if event.keycode == KEY_ESCAPE:
		finished.emit()
		return true
	return false


## Draw the preview on [param canvas] in terrain metres.
func draw(_canvas: Control, _mpp: float) -> void:
	pass


## The tool is put down.
func deactivate() -> void:
	pass

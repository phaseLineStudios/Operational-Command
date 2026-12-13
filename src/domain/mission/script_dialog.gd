class_name ScriptDialog
extends RefCounted
## A message a trigger script puts on screen. The table shows one at a time and calls
## [method TriggerSystem.close_dialog] when the player closes it.

var text: String
## Pause the mission while the dialog is up.
var pauses: bool
## Map point the dialog points at; INF for none.
var position_m: Vector2
## HQ table item it points at, e.g. "%Radio"; "" for none.
var target: String
var closed: bool = false


func _init(p_text: String, p_pauses: bool, p_position_m: Vector2, p_target: String) -> void:
	text = p_text
	pauses = p_pauses
	position_m = p_position_m
	target = p_target

class_name RadioMessage
extends RefCounted
## One transmission from a unit to the player: "ALPHA, moving out."

## The unit speaking.
var unit: SimUnit
## What it says, without its callsign.
var text: String
var priority: VoiceLine.Priority
## When it was queued, in radio clock seconds.
var queued_s: float
## Queue order, to keep messages of one instant in the order they were made.
var serial: int = 0


func _init(p_unit: SimUnit, p_text: String, p_priority: VoiceLine.Priority, p_at: float) -> void:
	unit = p_unit
	text = p_text
	priority = p_priority
	queued_s = p_at


## The full transmission: callsign first.
func spoken() -> String:
	return "%s, %s" % [unit.callsign, text]

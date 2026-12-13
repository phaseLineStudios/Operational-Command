class_name RadioMessage
extends RefCounted
## One transmission from a unit to the player: "ALPHA, moving out."

## The unit speaking; null for HQ (scripted messages).
var unit: SimUnit
## What it says, without its callsign.
var text: String
var priority: VoiceLine.Priority
## When it was queued, in radio clock seconds.
var queued_s: float
## Queue order, to keep messages of one instant in the order they were made.
var serial: int = 0
## Spoken as written, without the callsign first (scripted messages).
var plain: bool = false


func _init(p_unit: SimUnit, p_text: String, p_priority: VoiceLine.Priority, p_at: float) -> void:
	unit = p_unit
	text = p_text
	priority = p_priority
	queued_s = p_at


## The full transmission: callsign first.
func spoken() -> String:
	if plain or unit == null:
		return text
	return "%s, %s" % [unit.callsign, text]

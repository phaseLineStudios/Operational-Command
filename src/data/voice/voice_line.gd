class_name VoiceLine
extends Resource
## What a unit says on one kind of radio event: alternative phrases, how urgent it is and
## how long before the same unit says it again.
##
## Phrases may hold [code]{name}[/code] placeholders that the radio fills in.

## How urgent a message is; more urgent ones are sent first.
enum Priority { LOW, NORMAL, HIGH, URGENT }

## Alternative phrasings; one is picked at random.
@export var phrases: Array[String] = []
@export var priority: Priority = Priority.NORMAL
## Seconds before the same unit says this again; 0 = no limit.
@export var cooldown_s: float = 0.0


func to_dict() -> Dictionary:
	return {
		"phrases": phrases.duplicate(),
		"priority": Priority.keys()[priority],
		"cooldown_s": cooldown_s,
	}


static func from_dict(r: DictReader) -> VoiceLine:
	var l := VoiceLine.new()
	l.phrases = r.strings("phrases")
	l.priority = r.enum_index("priority", Priority.keys(), Priority.NORMAL) as Priority
	l.cooldown_s = r.number("cooldown_s")
	return l

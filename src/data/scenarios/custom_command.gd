class_name CustomCommand
extends Resource
## A scenario-specific voice command, e.g. "radio check", that fires a trigger when spoken.

## Phrase that activates the command.
@export var keyword: String = ""
## Extra words added to the speech recognizer's vocabulary for this command.
@export var additional_grammar: Array[String] = []
## Id of the [ScenarioTrigger] to fire.
@export var trigger_id: String = ""
## Also route the phrase through normal order parsing.
@export var route_as_order: bool = false


func to_dict() -> Dictionary:
	return {
		"keyword": keyword,
		"additional_grammar": additional_grammar.duplicate(),
		"trigger_id": trigger_id,
		"route_as_order": route_as_order,
	}


static func from_dict(r: DictReader) -> CustomCommand:
	var c := CustomCommand.new()
	c.keyword = r.string("keyword")
	c.additional_grammar = r.strings("additional_grammar")
	c.trigger_id = r.string("trigger_id")
	c.route_as_order = r.boolean("route_as_order")
	return c

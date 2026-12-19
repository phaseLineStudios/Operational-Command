class_name VoiceLines
extends Resource
## Everything units say on the radio: acknowledgements per order kind, lines per event,
## refusals per failure reason, and names for new commanders.
##
## Keys are names: order kinds ([code]MOVE[/code]), events ([code]AMMO_LOW[/code]) and
## failure reasons ([code]NO_PATH[/code]) as the radio names them.

## Order kind name -> alternative acknowledgements.
@export var acknowledgements: Dictionary[String, Array] = {}
## Event name -> what is said.
@export var events: Dictionary[String, VoiceLine] = {}
## Failure reason name -> alternative refusals; [code]FALLBACK[/code] covers the rest.
@export var failures: Dictionary[String, Array] = {}
## Names used when a new commander takes over a unit.
@export var commander_names: Array[String] = []


## Acknowledgements for [param kind]; generic ones if it has none.
func acknowledgements_for(kind: String) -> Array[String]:
	var out: Array[String] = ["Roger.", "Copy.", "Acknowledged."]
	if acknowledgements.has(kind):
		out.assign(acknowledgements[kind])
	return out


## Refusals for [param reason], or the fallback ones.
func failures_for(reason: String) -> Array[String]:
	var out: Array[String] = ["Unable to comply."]
	if failures.has(reason):
		out.assign(failures[reason])
	elif failures.has("FALLBACK"):
		out.assign(failures["FALLBACK"])
	return out


func to_dict() -> Dictionary:
	var ev := {}
	for k in events:
		ev[k] = events[k].to_dict()
	return {
		"acknowledgements": acknowledgements.duplicate(true),
		"events": ev,
		"failures": failures.duplicate(true),
		"commander_names": commander_names.duplicate(),
	}


static func from_dict(r: DictReader) -> VoiceLines:
	var v := VoiceLines.new()
	var acks := r.child("acknowledgements")
	for k in acks.keys():
		v.acknowledgements[k] = acks.strings(k)
	var ev := r.child("events")
	for k in ev.keys():
		v.events[k] = VoiceLine.from_dict(ev.child(k))
	var f := r.child("failures")
	for k in f.keys():
		v.failures[k] = f.strings(k)
	v.commander_names = r.strings("commander_names")
	return v


## Schema history of the voice lines file. v1 is the first version (merged from the
## old acknowledgement and auto-response files); v2 has five priorities, not four.
static func migrator() -> SchemaMigrator:
	return SchemaMigrator.new(
		"voice lines", [func(d: Dictionary) -> Dictionary: return d, _five_priorities]
	)


static func _five_priorities(d: Dictionary) -> Dictionary:
	var names := {"LOW": "DEFERRED", "NORMAL": "ROUTINE", "HIGH": "PRIORITY", "URGENT": "IMMEDIATE"}
	var events: Dictionary = d.get("events", {})
	for line: Variant in events.values():
		if line is Dictionary:
			var l: Dictionary = line
			l["priority"] = names.get(l.get("priority", "NORMAL"), "ROUTINE")
	return d

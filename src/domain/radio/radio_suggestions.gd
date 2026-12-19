class_name RadioSuggestions
extends RefCounted
## Words that could come next in a transmission being spoken, for the radio subtitles:
## a callsign first, then an action, then what that action takes (directions, distances,
## grid, places, targets, rounds, report kinds).
##
## Only the player's own callsigns and enemies already designated are offered.

## Actions offered after a callsign.
const ACTIONS: Array[String] = [
	"move",
	"attack",
	"defend",
	"recon",
	"fire",
	"report",
	"hold",
	"cancel",
	"retreat",
	"lay mines",
	"hold fire",
	"open fire",
	"return fire only",
	"dismount",
	"mount up",
]
## Distances offered after a direction.
const DISTANCES: Array[String] = ["100", "200", "500", "1000", "1500", "2000"]
## Example grid references offered after "grid".
const GRID_EXAMPLES: Array[String] = ["123456", "12345678"]
## Spoken compass points.
const DIRECTIONS: Array[String] = [
	"north", "north east", "east", "south east", "south", "south west", "west", "north west"
]

var _grammar: RadioGrammar
var _world: SimWorld
var _reports: UnitReports


func _init(grammar: RadioGrammar, world: SimWorld, reports: UnitReports) -> void:
	_grammar = grammar
	_world = world
	_reports = reports


## Words that may follow [param text].
func next_words(text: String) -> Array[String]:
	var tokens := _grammar.tokens(text)
	var callsign := ""
	var kind := -1
	var direction := false
	var target := false
	for t in tokens:
		if _grammar.callsigns.has(t):
			if kind >= 0:
				target = true
			else:
				callsign = t
		elif RadioGrammar.ACTIONS.has(t):
			kind = RadioGrammar.ACTIONS[t]
		elif RadioGrammar.DIRECTIONS.has(t):
			direction = true
	if callsign.is_empty():
		return own_callsigns()
	if kind < 0:
		return ACTIONS.duplicate()
	var last := tokens[tokens.size() - 1]
	var after_number := last.is_valid_int() or RadioGrammar.NUMBERS.has(last)
	match kind:
		RadioOrder.Kind.HOLD, RadioOrder.Kind.CANCEL, RadioOrder.Kind.RETREAT:
			return []
		RadioOrder.Kind.HOLD_FIRE, RadioOrder.Kind.OPEN_FIRE, RadioOrder.Kind.RETURN_FIRE:
			return []
		RadioOrder.Kind.DISMOUNT, RadioOrder.Kind.MOUNT:
			return []
		RadioOrder.Kind.REPORT:
			return ["status", "position", "contact", "supply"]
		RadioOrder.Kind.ATTACK:
			if not target and not direction:
				return known_enemies() + _destinations()
	if last == "grid":
		return GRID_EXAMPLES.duplicate()
	if after_number:
		return (
			["metres", "kilometres", "rounds"]
			if kind == RadioOrder.Kind.FIRE
			else ["metres", "kilometres"]
		)
	if RadioGrammar.DIRECTIONS.has(last):
		return DISTANCES.duplicate()
	if kind == RadioOrder.Kind.FIRE and RadioGrammar.FIRE_KINDS.has(last):
		return _destinations()
	if kind == RadioOrder.Kind.FIRE and not direction:
		return ["he", "smoke", "illumination"] + _destinations()
	return [] if direction else _destinations()


## Callsigns of the player's units, lower case as spoken.
func own_callsigns() -> Array[String]:
	var out: Array[String] = []
	for u in _world.active_on(_reports.side):
		if u.playable:
			out.append(u.callsign.to_lower())
	return out


## Designations of enemies already reported.
func known_enemies() -> Array[String]:
	var out: Array[String] = []
	for u: SimUnit in _reports.designated:
		if u.is_active():
			out.append(u.callsign.to_lower())
	return out


func _destinations() -> Array[String]:
	var out: Array[String] = DIRECTIONS.duplicate()
	out.append("grid")
	for token in _grammar.place_names:
		out.append(_grammar.place_names[token])
	return out

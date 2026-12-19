class_name RadioGrammar
extends RefCounted
## The words the radio understands: callsigns, actions, directions, numbers and units, plus
## one mission's own callsigns, place names and custom commands.
##
## [method tokens] lower-cases the text, drops punctuation and splits it into words, then
## joins multi-word phrases ("x ray", "fall back", "proceed cautiously", a place name) into
## one token, so the parser reads one token per meaning. Phrases use only words the speech
## model knows ("x ray", not "xray"); see [method vocabulary].

## NATO alphabet callsigns: token -> callsign.
const NATO: Dictionary[String, String] = {
	"alpha": "ALPHA",
	"bravo": "BRAVO",
	"charlie": "CHARLIE",
	"delta": "DELTA",
	"echo": "ECHO",
	"foxtrot": "FOXTROT",
	"golf": "GOLF",
	"hotel": "HOTEL",
	"india": "INDIA",
	"juliet": "JULIETT",
	"kilo": "KILO",
	"lima": "LIMA",
	"mike": "MIKE",
	"november": "NOVEMBER",
	"oscar": "OSCAR",
	"papa": "PAPA",
	"quebec": "QUEBEC",
	"romeo": "ROMEO",
	"sierra": "SIERRA",
	"tango": "TANGO",
	"uniform": "UNIFORM",
	"victor": "VICTOR",
	"whiskey": "WHISKEY",
	"xray": "XRAY",
	"yankee": "YANKEE",
	"zulu": "ZULU",
}
## Action words: token -> order kind.
const ACTIONS: Dictionary[String, RadioOrder.Kind] = {
	"move": RadioOrder.Kind.MOVE,
	"advance": RadioOrder.Kind.MOVE,
	"proceed": RadioOrder.Kind.MOVE,
	"shift": RadioOrder.Kind.MOVE,
	"head": RadioOrder.Kind.MOVE,
	"relocate": RadioOrder.Kind.MOVE,
	"go": RadioOrder.Kind.MOVE,
	"hold": RadioOrder.Kind.HOLD,
	"halt": RadioOrder.Kind.HOLD,
	"stop": RadioOrder.Kind.HOLD,
	"cancel": RadioOrder.Kind.CANCEL,
	"abort": RadioOrder.Kind.CANCEL,
	"attack": RadioOrder.Kind.ATTACK,
	"engage": RadioOrder.Kind.ATTACK,
	"assault": RadioOrder.Kind.ATTACK,
	"defend": RadioOrder.Kind.DEFEND,
	"block": RadioOrder.Kind.DEFEND,
	"recon": RadioOrder.Kind.RECON,
	"recce": RadioOrder.Kind.RECON,
	"scout": RadioOrder.Kind.RECON,
	"fire": RadioOrder.Kind.FIRE,
	"suppress": RadioOrder.Kind.FIRE,
	"shell": RadioOrder.Kind.FIRE,
	"report": RadioOrder.Kind.REPORT,
	"sitrep": RadioOrder.Kind.REPORT,
	"retreat": RadioOrder.Kind.RETREAT,
	"withdraw": RadioOrder.Kind.RETREAT,
	"pullback": RadioOrder.Kind.RETREAT,
	"disengage": RadioOrder.Kind.RETREAT,
	"lay": RadioOrder.Kind.ENGINEER,
	"place": RadioOrder.Kind.ENGINEER,
	"build": RadioOrder.Kind.ENGINEER,
	"construct": RadioOrder.Kind.ENGINEER,
	"engineer": RadioOrder.Kind.ENGINEER,
	"blow": RadioOrder.Kind.ENGINEER,
	"demolish": RadioOrder.Kind.ENGINEER,
	"clear": RadioOrder.Kind.ENGINEER,
	"breach": RadioOrder.Kind.ENGINEER,
	"@holdfire": RadioOrder.Kind.HOLD_FIRE,
	"@openfire": RadioOrder.Kind.OPEN_FIRE,
	"@returnfire": RadioOrder.Kind.RETURN_FIRE,
	"dismount": RadioOrder.Kind.DISMOUNT,
	"debus": RadioOrder.Kind.DISMOUNT,
	"@mountup": RadioOrder.Kind.MOUNT,
}
## Compass directions: token -> unit vector (north is -y).
const DIRECTIONS: Dictionary[String, Vector2] = {
	"north": Vector2(0, -1),
	"south": Vector2(0, 1),
	"east": Vector2(1, 0),
	"west": Vector2(-1, 0),
	"northeast": Vector2(0.70710678, -0.70710678),
	"northwest": Vector2(-0.70710678, -0.70710678),
	"southeast": Vector2(0.70710678, 0.70710678),
	"southwest": Vector2(-0.70710678, 0.70710678),
}
## Number words: token -> value.
const NUMBERS: Dictionary[String, int] = {
	"zero": 0,
	"oh": 0,
	"one": 1,
	"two": 2,
	"three": 3,
	"tree": 3,  # radio pronunciation
	"free": 3,  # how the speech model hears many speakers' "three"; "weapons free" is a phrase
	"four": 4,
	"five": 5,
	"fife": 5,  # radio pronunciation
	"six": 6,
	"seven": 7,
	"eight": 8,
	"nine": 9,
	"niner": 9,
	"ten": 10,
	"eleven": 11,
	"twelve": 12,
	"thirteen": 13,
	"fourteen": 14,
	"fifteen": 15,
	"sixteen": 16,
	"seventeen": 17,
	"eighteen": 18,
	"nineteen": 19,
	"twenty": 20,
	"thirty": 30,
	"forty": 40,
	"fifty": 50,
	"sixty": 60,
	"seventy": 70,
	"eighty": 80,
	"ninety": 90,
	"hundred": 100,
	"thousand": 1000,
}
## Distance units: token -> measure.
const MEASURES: Dictionary[String, RadioOrder.Measure] = {
	"m": RadioOrder.Measure.METRES,
	"meter": RadioOrder.Measure.METRES,
	"meters": RadioOrder.Measure.METRES,
	"metre": RadioOrder.Measure.METRES,
	"metres": RadioOrder.Measure.METRES,
	"km": RadioOrder.Measure.KILOMETRES,
	"kilometer": RadioOrder.Measure.KILOMETRES,
	"kilometers": RadioOrder.Measure.KILOMETRES,
	"kilometre": RadioOrder.Measure.KILOMETRES,
	"kilometres": RadioOrder.Measure.KILOMETRES,
	"click": RadioOrder.Measure.KILOMETRES,
	"clicks": RadioOrder.Measure.KILOMETRES,
	"klick": RadioOrder.Measure.KILOMETRES,
	"square": RadioOrder.Measure.SQUARES,
	"squares": RadioOrder.Measure.SQUARES,
	"blocks": RadioOrder.Measure.SQUARES,
}
## What to report: token -> report kind.
const REPORTS: Dictionary[String, RadioOrder.ReportKind] = {
	"status": RadioOrder.ReportKind.STATUS,
	"position": RadioOrder.ReportKind.POSITION,
	"location": RadioOrder.ReportKind.POSITION,
	"contact": RadioOrder.ReportKind.CONTACT,
	"contacts": RadioOrder.ReportKind.CONTACT,
	"supply": RadioOrder.ReportKind.SUPPLY,
	"supplies": RadioOrder.ReportKind.SUPPLY,
	"ammo": RadioOrder.ReportKind.SUPPLY,
	"ammunition": RadioOrder.ReportKind.SUPPLY,
	"fuel": RadioOrder.ReportKind.SUPPLY,
}
## Artillery rounds: token -> fire kind.
const FIRE_KINDS: Dictionary[String, SimOrders.FireKind] = {
	"he": SimOrders.FireKind.HE,
	"ap": SimOrders.FireKind.HE,
	"fragmentation": SimOrders.FireKind.HE,
	"antipersonnel": SimOrders.FireKind.HE,
	"smoke": SimOrders.FireKind.SMOKE,
	"illumination": SimOrders.FireKind.ILLUM,
	"flare": SimOrders.FireKind.ILLUM,
	"flares": SimOrders.FireKind.ILLUM,
}
## Engineer work: token -> task.
const TASKS: Dictionary[String, EngineerTask.Kind] = {
	"mine": EngineerTask.Kind.MINE,
	"mines": EngineerTask.Kind.MINE,
	"minefield": EngineerTask.Kind.MINE,
	"demo": EngineerTask.Kind.DEMOLITION,
	"demolition": EngineerTask.Kind.DEMOLITION,
	"demolitions": EngineerTask.Kind.DEMOLITION,
	"charge": EngineerTask.Kind.DEMOLITION,
	"charges": EngineerTask.Kind.DEMOLITION,
	"bridge": EngineerTask.Kind.BRIDGE,
	"bridges": EngineerTask.Kind.BRIDGE,
}
## Route preferences: token -> [enum PathGrid.Route].
const ROUTES: Dictionary[String, PathGrid.Route] = {
	"@roads": PathGrid.Route.ROADS,
	"@shortest": PathGrid.Route.SHORTEST,
	"@cover": PathGrid.Route.COVER,
}
## Multi-word phrases: spoken words -> the token they stand for.
const PHRASES: Dictionary[String, String] = {
	"x ray": "xray",
	"sit rep": "sitrep",
	"fall back": "retreat",
	"pull back": "retreat",
	"north east": "northeast",
	"north west": "northwest",
	"south east": "southeast",
	"south west": "southwest",
	"high explosive": "he",
	"anti personnel": "antipersonnel",
	"stick to roads": "@roads",
	"via roads": "@roads",
	"use roads": "@roads",
	"by road": "@roads",
	"shortest route": "@shortest",
	"shortest way": "@shortest",
	"proceed cautiously": "@cover",
	"keep to cover": "@cover",
	"use cover": "@cover",
	"stay in cover": "@cover",
	"hold fire": "@holdfire",
	"cease fire": "@holdfire",
	"weapons hold": "@holdfire",
	"open fire": "@openfire",
	"weapons free": "@openfire",
	"fire at will": "@openfire",
	"return fire": "@returnfire",
	"return fire only": "@returnfire",
	"weapons tight": "@returnfire",
	"mount up": "@mountup",
	"get in": "@mountup",
}
## Words that mean nothing to an order (radio procedure, articles, prepositions).
const IGNORED: Array[String] = [
	"over",
	"out",
	"roger",
	"wilco",
	"copy",
	"how",
	"i",
	"we",
	"be",
	"the",
	"a",
	"an",
	"to",
	"toward",
	"towards",
	"into",
	"onto",
	"at",
	"on",
	"for",
	"from",
	"of",
	"in",
	"by",
	"now",
	"immediately",
	"then",
	"and",
	"this",
	"is",
	"here",
	"there",
	"please",
	"your",
	"you",
]
## Tokens the speech model cannot hear as one word; they are spoken as their phrase.
const WRITTEN_ONLY: Array[String] = [
	"xray", "sitrep", "northeast", "northwest", "southeast", "southwest"
]
## Other words with a meaning of their own.
const KEYWORDS: Array[String] = ["direct", "grid", "round", "rounds"]

## Mission callsigns: token -> callsign ([constant NATO] included).
var callsigns: Dictionary[String, String] = NATO.duplicate()
## Map places: token -> position in metres.
var places: Dictionary[String, Vector2] = {}
## Place tokens -> name as on the map.
var place_names: Dictionary[String, String] = {}
## Mission commands: token -> command.
var customs: Dictionary[String, CustomCommand] = {}

var _phrases: Dictionary[String, String] = PHRASES.duplicate()
var _longest: int = 3


## Add a unit's [param callsign] (any case, may be several words).
func add_callsign(callsign: String) -> void:
	var words := split(callsign)
	if words.is_empty():
		return
	var token := words[0] if words.size() == 1 else "@unit:" + callsign.to_upper()
	callsigns[token] = callsign.to_upper()
	if words.size() > 1:
		_add_phrase(words, token)


## Add a map label [param name] at [param pos_m] as a place that can be named in orders.
func add_place(name: String, pos_m: Vector2) -> void:
	var words := split(name)
	if words.is_empty():
		return
	var token := "@place:%d" % places.size()
	places[token] = pos_m
	place_names[token] = name.strip_edges()
	_add_phrase(words, token)


## Add a mission command, heard when its keyword is spoken.
func add_custom(command: CustomCommand) -> void:
	var words := split(command.keyword)
	if words.is_empty():
		return
	var token := "@custom:%d" % customs.size()
	customs[token] = command
	_add_phrase(words, token)


## Add every unit callsign, map label and custom command of a mission.
func add_mission(world: SimWorld, commands: Array[CustomCommand] = []) -> void:
	for u: SimUnit in world.units + world.waiting:
		add_callsign(u.callsign)
	for l in world.terrain_data.labels:
		add_place(l.text, l.pos)
	for c in commands:
		add_custom(c)


## The tokens of [param text]: words with phrases joined.
func tokens(text: String) -> PackedStringArray:
	var words := split(text)
	var out := PackedStringArray()
	var i := 0
	while i < words.size():
		var joined := false
		for n in range(mini(_longest, words.size() - i), 0, -1):
			var phrase := " ".join(words.slice(i, i + n))
			if _phrases.has(phrase):
				out.append(_phrases[phrase])
				i += n
				joined = true
				break
		if not joined:
			out.append(words[i])
			i += 1
	# The speech model hears "to" before a name as "two" ("move two checkpoint kilo").
	for k in out.size() - 1:
		var next := out[k + 1]
		if out[k] == "two" and (callsigns.has(next) or places.has(next) or next == "grid"):
			out[k] = "to"
	return out


## Every word a speaker may say, for the speech recognizer: no phrase tokens, only the
## words they are spoken as, plus [code][unk][/code] for anything else.
func vocabulary() -> PackedStringArray:
	var seen: Dictionary[String, bool] = {}
	var tables: Array[Array] = [
		callsigns.keys(),
		ACTIONS.keys(),
		DIRECTIONS.keys(),
		NUMBERS.keys(),
		MEASURES.keys(),
		REPORTS.keys(),
		FIRE_KINDS.keys(),
		TASKS.keys(),
		IGNORED,
		KEYWORDS,
		_phrases.keys(),
	]
	for c: CustomCommand in customs.values():
		tables.append(Array(c.additional_grammar))
	for table in tables:
		for entry: String in table:
			if entry.begins_with("@") or entry in WRITTEN_ONLY:
				continue
			for w in split(entry):
				seen[w] = true
	var out := PackedStringArray(seen.keys())
	out.sort()
	out.append("[unk]")
	return out


## Lower-case words of [param text]: letters and digits only, dashes split words.
static func split(text: String) -> PackedStringArray:
	var s := text.to_lower().replace("-", " ").replace("_", " ")
	var cleaned := ""
	for ch in s:
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == " ":
			cleaned += ch
	return cleaned.split(" ", false)


func _add_phrase(words: PackedStringArray, token: String) -> void:
	_phrases[" ".join(words)] = token
	_longest = maxi(_longest, words.size())

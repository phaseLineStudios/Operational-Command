class_name ScriptBuiltins
extends RefCounted
## The language's own functions and values: print, String, Number, pos, Math and Object.


## [code]Math[/code]: numbers and chance.
class MathObject:
	extends ScriptObject
	## Draws [method method] random numbers; the mission's, so replays match.
	var rng: RandomNumberGenerator

	func _init(p_rng: RandomNumberGenerator) -> void:
		rng = p_rng

	func type_name() -> String:
		return "Math"

	func field(name: String) -> Variant:
		return PI if name == "PI" else super.field(name)

	func method(_run: ScriptRun, name: String, args: Array) -> Variant:
		for a: Variant in args:
			if typeof(a) != TYPE_INT and typeof(a) != TYPE_FLOAT:
				return ScriptValues.fail("Math.%s needs numbers" % name)
		var x: float = args[0] if args.size() > 0 else 0.0
		var y: float = args[1] if args.size() > 1 else 0.0
		match name:
			"floor":
				return int(floorf(x))
			"ceil":
				return int(ceilf(x))
			"round":
				return int(roundf(x))
			"abs":
				return absf(x)
			"sqrt":
				return sqrt(x)
			"pow":
				return pow(x, y)
			"min", "max":
				if args.is_empty():
					return ScriptValues.fail("Math.%s needs numbers" % name)
				var out: float = args[0]
				for a: float in args:
					out = minf(out, a) if name == "min" else maxf(out, a)
				return out
			"clamp":
				var z: float = args[2] if args.size() > 2 else y
				return clampf(x, y, z)
			"random":
				return rng.randf()
			"randomInt":
				return rng.randi_range(int(x), int(y))
		return super.method(_run, name, args)


## [code]Object[/code]: what is in an object.
class ObjectFunctions:
	extends ScriptObject

	func type_name() -> String:
		return "ObjectFunctions"

	func method(_run: ScriptRun, name: String, args: Array) -> Variant:
		if args.size() != 1 or not args[0] is Dictionary:
			return ScriptValues.fail("Object.%s needs one object" % name)
		var o: Dictionary = args[0]
		match name:
			"keys":
				return o.keys()
			"values":
				return o.values()
		return super.method(_run, name, args)


## The docs group of the language's own functions.
const GROUP := "Language"
const MATH_DOCS: Array[Array] = [
	["floor", "x", "The whole number at or below x.", "number"],
	["ceil", "x", "The whole number at or above x.", "number"],
	["round", "x", "x rounded to the nearest whole number.", "number"],
	["abs", "x", "x without its sign.", "number"],
	["sqrt", "x", "The square root of x.", "number"],
	["pow", "x, power", "x to the power.", "number"],
	["min", "x...", "The smallest of the numbers.", "number"],
	["max", "x...", "The largest of the numbers.", "number"],
	["clamp", "x, low, high", "x kept between low and high.", "number"],
	["random", "", "A random number from 0 up to 1.", "number"],
	["randomInt", "low, high", "A random whole number from low to high (both may come).", "number"],
]


## Put the language's docs in [param host].
static func document(host: ScriptHost) -> void:
	var docs: Array[ScriptDoc] = [
		ScriptDoc.new(
			"print",
			"value...",
			"Write the values to the game log.",
			"",
			'print("Alpha has", unit("ALPHA").strength)'
		),
		ScriptDoc.new("String", "value", "The value as text.", "text", "String(42)"),
		ScriptDoc.new(
			"Number", "value", 'The text as a number ("12.5" -> 12.5); 0 if not.', "number"
		),
		ScriptDoc.new(
			"pos",
			"x, y",
			"A map position, in metres from the map's top left.",
			"Position",
			"pos(1200, 800)"
		),
		ScriptDoc.field("Math", "Numbers and chance: Math.floor(x), Math.random(), ...", "Math"),
		ScriptDoc.field(
			"Object", "Object.keys(o) and Object.values(o): what is in an object.", "Object"
		),
	]
	for d in docs:
		d.group = GROUP
		host.add(d)
	var math: Array[ScriptDoc] = [ScriptDoc.field("PI", "3.14159...", "number")]
	for row in MATH_DOCS:
		var n: String = row[0]
		var p: String = row[1]
		var h: String = row[2]
		var r: String = row[3]
		math.append(ScriptDoc.new(n, p, h, r))
	host.types["Math"] = math
	host.types["Object"] = [
		ScriptDoc.new("keys", "object", "The object's keys.", "list"),
		ScriptDoc.new("values", "object", "The object's values.", "list"),
	]
	host.types["Position"] = [
		ScriptDoc.field("x", "Metres east from the map's left edge.", "number"),
		ScriptDoc.field("y", "Metres south from the map's top edge.", "number"),
		ScriptDoc.new("distanceTo", "position", "Metres to the other position.", "number"),
	]
	ScriptLists.document(host)


## Call the language function [param name].
static func call_function(_run: ScriptRun, name: String, args: Array) -> Variant:
	match name:
		"print":
			Log.info(
				"script",
				" ".join(args.map(func(a: Variant) -> String: return ScriptValues.text(a)))
			)
			return null
		"String":
			return ScriptValues.text(args[0])
		"Number":
			var v: Variant = args[0]
			if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
				return v
			var s := ScriptValues.text(v)
			return s.to_float() if s.is_valid_float() else 0
		"pos":
			if (
				typeof(args[0]) not in [TYPE_INT, TYPE_FLOAT]
				or typeof(args[1]) not in [TYPE_INT, TYPE_FLOAT]
			):
				return ScriptValues.fail("pos needs two numbers")
			var x: float = args[0]
			var y: float = args[1]
			return Vector2(x, y)
	return ScriptValues.fail("unknown function '%s'" % name)


## The language value [param name].
static func value(host: ScriptHost, name: String) -> Variant:
	match name:
		"Math":
			return MathObject.new(host.rng)
		"Object":
			return ObjectFunctions.new()
	return ScriptValues.fail("unknown name '%s'" % name)

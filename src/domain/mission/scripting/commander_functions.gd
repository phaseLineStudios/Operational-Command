class_name CommanderFunctions
extends RefCounted
## Script functions for units and the sides' commanders. Units are named by callsign or id;
## sides are "friend", "enemy", "player" (the player's own units) or "any".

## [name, parameters, help, returns, example, group] per function.
const ENTRIES: Array[Array] = [
	[
		"unit",
		"callsignOrId",
		"The unit with this callsign or id.",
		"Unit or null",
		'unit("ALPHA").strength',
		"Units"
	],
	[
		"units",
		"side?",
		'Every unit still in the fight on a side ("any" by default).',
		"list of Unit",
		'for (let u of units("enemy")) { ... }',
		"Units"
	],
	[
		"unitsInArea",
		"side, center, size, shape?",
		(
			'Units of a side in a box (shape "rect", size pos(width, height)) or circle'
			+ ' (shape "circle", diameter the larger side).'
		),
		"list of Unit",
		'unitsInArea("enemy", pos(1000, 1000), pos(400, 400))',
		"Units"
	],
	[
		"findUnitByRole",
		"role",
		"The first player unit with this deployment role.",
		"Unit or null",
		'findUnitByRole("RECON")',
		"Units"
	],
	[
		"setPosture",
		"side, posture",
		(
			'Set a side\'s commander posture: side "friend" or "enemy", posture "defend",'
			+ ' "attack", "delay" or "screen".'
		),
		"true/false",
		'setPosture("enemy", "attack")',
		"Commanders"
	],
	[
		"addCommanderArea",
		"side, kind, center, radius?, name?",
		'Give a side\'s commander an area: kind "hold", "take" or "fall_back"; radius in metres (200).',
		"true/false",
		'addCommanderArea("enemy", "take", pos(2400, 1800), 300)',
		"Commanders"
	],
	[
		"clearCommanderAreas",
		"side, kind?",
		"Remove a side's commander areas (of one kind, or all).",
		"",
		'clearCommanderAreas("enemy")',
		"Commanders"
	],
]
## Words for sides in scripts.
const SIDES: Array[String] = ["friend", "enemy", "player", "any"]


## Put the docs of every function in [param host].
static func document(host: ScriptHost) -> void:
	for row in ENTRIES:
		host.add(MissionFunctions.doc(row))


## Run the function [param name].
static func call_function(s: TriggerSystem, name: String, args: Array) -> Variant:
	var arg := ScriptValues.text(args[0]) if args.size() > 0 else ""
	match name:
		"unit":
			var u := s.find_unit(arg)
			return s.host.unit_object(u) if u else null
		"units":
			return _units(
				s, arg if args.size() > 0 else "any", func(_u: SimUnit) -> bool: return true
			)
		"unitsInArea":
			if not (args[1] is Vector2 and args[2] is Vector2):
				return ScriptValues.fail("unitsInArea needs pos(...) for its center and size")
			var center: Vector2 = args[1]
			var size: Vector2 = args[2]
			var circle := args.size() > 3 and ScriptValues.text(args[3]).to_lower() == "circle"
			return _units(
				s,
				arg,
				func(u: SimUnit) -> bool:
					return TriggerSystem.inside(u.position_m, center, size, circle)
			)
		"findUnitByRole":
			for u in s.world.units:
				if u.playable and u.template.role == arg:
					return s.host.unit_object(u)
			return null
		"setPosture":
			return _posture(s, arg, ScriptValues.text(args[1]))
		"addCommanderArea":
			return _add_area(s, args)
		"clearCommanderAreas":
			var c := _commander(s, arg)
			var kind := ScriptValues.text(args[1]).to_upper() if args.size() > 1 else ""
			if c:
				c.intent.areas = c.intent.areas.filter(
					func(a: IntentArea) -> bool:
						return kind != "" and IntentArea.Kind.find_key(a.kind) != kind
				)
				c.replan()
			return null
	return ScriptValues.fail("unknown function '%s'" % name)


## True if [param u] is on [param side] (one of [constant SIDES]).
static func on_side(u: SimUnit, side: String) -> bool:
	match side.to_lower():
		"friend":
			return u.side == Stance.Side.FRIEND
		"enemy":
			return u.side == Stance.Side.ENEMY
		"player":
			return u.playable
	return true


static func _units(s: TriggerSystem, side: String, take: Callable) -> Variant:
	if not side.to_lower() in SIDES:
		return ScriptValues.fail('unknown side "%s": use one of %s' % [side, ", ".join(SIDES)])
	var out := []
	for u in s.world.units:
		if u.is_active() and on_side(u, side) and take.call(u):
			out.append(s.host.unit_object(u))
	return out


static func _commander(s: TriggerSystem, side: String) -> Commander:
	var i: int = Stance.Side.keys().find(side.to_upper())
	return s.commanders.get(i) if i >= 0 else null


static func _posture(s: TriggerSystem, side: String, posture: String) -> bool:
	var c := _commander(s, side)
	var p: int = CommanderIntent.Posture.keys().find(posture.to_upper())
	if c == null or p < 0:
		return false
	c.intent.posture = p as CommanderIntent.Posture
	c.replan(true)
	return true


static func _add_area(s: TriggerSystem, args: Array) -> Variant:
	if args.size() < 3 or not args[2] is Vector2:
		return ScriptValues.fail("addCommanderArea needs pos(...) for its center")
	var c := _commander(s, ScriptValues.text(args[0]))
	var k: int = IntentArea.Kind.keys().find(ScriptValues.text(args[1]).to_upper())
	if c == null or k < 0:
		return false
	var a := IntentArea.new()
	a.kind = k as IntentArea.Kind
	a.center_m = args[2]
	a.radius_m = args[3] if args.size() > 3 and typeof(args[3]) in [TYPE_INT, TYPE_FLOAT] else 200.0
	a.name = ScriptValues.text(args[4]) if args.size() > 4 else ""
	c.intent.areas.append(a)
	c.replan()
	return true

class_name ScriptTrigger
extends ScriptObject
## A trigger as scripts see it: thisTrigger.unitsInside("enemy"), trigger("ambush").activate()

## Fields: name -> [help, returns].
const FIELDS: Dictionary[String, Array] = {
	"id": ["The trigger's id.", "text"],
	"title": ["Its title.", "text"],
	"isActive": ["True while it is active.", "true/false"],
	"center": ["The middle of its area.", "Position"],
	"size": ["Its area's width and height (a circle's diameter is the larger).", "Position"],
	"shape": ['"rect" or "circle".', "text"],
}
## Methods: name -> [params, help, returns].
const METHODS: Dictionary[String, Array] = {
	"unitsInside": ["side?", 'Units of a side ("any" by default) in its area.', "list of Unit"],
	"countInside": ["side?", "How many units of a side are in its area.", "number"],
	"contains": ["unitOrPosition", "True if the unit or position is in its area.", "true/false"],
	"activate":
	["", "Activate it now, whatever its condition (once, if it runs once).", "true/false"],
}

var trigger: ScenarioTrigger
var _system_ref: WeakRef


func _init(p_trigger: ScenarioTrigger, system: TriggerSystem) -> void:
	trigger = p_trigger
	_system_ref = weakref(system)


## Put the type's docs in [param host].
static func document(host: ScriptHost) -> void:
	host.types["Trigger"] = ScriptTypeDocs.from_tables(FIELDS, METHODS)


func type_name() -> String:
	return "Trigger"


func text() -> String:
	return trigger.id


func field(name: String) -> Variant:
	var s: TriggerSystem = _system_ref.get_ref()
	match name:
		"id":
			return trigger.id
		"title":
			return trigger.title
		"isActive":
			return s.is_active(trigger.id)
		"center":
			return trigger.center_m
		"size":
			return trigger.size_m
		"shape":
			return "circle" if trigger.shape == ScenarioTrigger.Shape.CIRCLE else "rect"
	return super.field(name)


func method(run: ScriptRun, name: String, args: Array) -> Variant:
	var bad := ScriptTypeDocs.check_args("Trigger", name, METHODS, args)
	if bad:
		return bad
	var s: TriggerSystem = _system_ref.get_ref()
	var side := ScriptValues.text(args[0]) if args.size() > 0 else "any"
	match name:
		"unitsInside", "countInside":
			if not side.to_lower() in CommanderFunctions.SIDES:
				return ScriptValues.fail('unknown side "%s"' % side)
			var out := []
			for u in s.world.units:
				if u.is_active() and CommanderFunctions.on_side(u, side) and _holds(u.position_m):
					out.append(s.host.unit_object(u))
			return out if name == "unitsInside" else out.size()
		"contains":
			var other: Variant = args[0]
			if other is ScriptUnit:
				return _holds((other as ScriptUnit).unit.position_m)
			if other is Vector2:
				var p: Vector2 = other
				return _holds(p)
			return ScriptValues.fail("contains needs a unit or a position")
		"activate":
			return s.activate(trigger.id)
	return super.method(run, name, args)


func _holds(p: Vector2) -> bool:
	var circle := trigger.shape == ScenarioTrigger.Shape.CIRCLE
	return TriggerSystem.inside(p, trigger.center_m, trigger.size_m, circle)

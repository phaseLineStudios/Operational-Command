class_name MissionHost
extends ScriptHost
## What scenario scripts can use: the language, the game's functions, units, objectives,
## triggers and the mission events. Made without a [member system] it only knows the docs and
## the scenario's names, for the editor's checks and the help dialog.

## The running mission's triggers; null in the editor.
var system: TriggerSystem:
	get:
		var s: TriggerSystem = _system_ref.get_ref() if _system_ref else null
		return s

var _system_ref: WeakRef
var _functions: MissionFunctions
# Names scripts may write in quotes, to catch typos (units are left out: the player's are
# only known once deployed).
var _objective_ids: Array[String] = []
var _trigger_ids: Array[String] = []
var _units: Dictionary[SimUnit, ScriptUnit] = {}
var _objectives: Dictionary[String, ScriptObjective] = {}
var _triggers: Dictionary[String, ScriptTrigger] = {}


## A host for [param scenario] (null: docs only); [param p_system] when a mission runs.
func _init(scenario: ScenarioData = null, p_system: TriggerSystem = null) -> void:
	super()
	MissionFunctions.document(self)
	CommanderFunctions.document(self)
	ScriptUnit.document(self)
	ScriptObjective.document(self)
	ScriptTrigger.document(self)
	MissionEvents.document(self)
	var here := ScriptDoc.field(
		"thisTrigger", "The trigger whose box is running (in a trigger's boxes).", "Trigger"
	)
	here.group = "Mission"
	add(here)
	if p_system:
		_system_ref = weakref(p_system)
		_functions = MissionFunctions.new(p_system)
	if scenario == null:
		return
	if scenario.briefing:
		for o in scenario.briefing.objectives:
			_objective_ids.append(o.id)
	for t in scenario.triggers:
		_trigger_ids.append(t.id)


func call_function(run: ScriptRun, name: String, args: Array) -> Variant:
	if _functions and has_function(name) and docs[name].group != ScriptBuiltins.GROUP:
		return _functions.call_function(run, name, args)
	return super.call_function(run, name, args)


func value(run: ScriptRun, name: String) -> Variant:
	if name == "thisTrigger":
		return ScriptValues.fail("thisTrigger is only there in a trigger's boxes")
	return super.value(run, name)


func check_literal(name: String, index: int, arg: Variant) -> String:
	if index != 0 or typeof(arg) != TYPE_STRING:
		return ""
	var text: String = arg
	match name:
		"objective":
			if not text in _objective_ids:
				return 'there is no objective "%s" in the briefing' % text
		"trigger":
			if not text in _trigger_ids:
				return 'there is no trigger "%s"' % text
		"units", "unitsInArea":
			if not text.to_lower() in CommanderFunctions.SIDES:
				return 'unknown side "%s": use %s' % [text, ", ".join(CommanderFunctions.SIDES)]
	return ""


## The script object of [param u] (the same one every time).
func unit_object(u: SimUnit) -> ScriptUnit:
	if not _units.has(u):
		_units[u] = ScriptUnit.new(u, system)
	return _units[u]


## The script object of the objective [param id]; null if there is none.
func objective_object(id: String) -> ScriptObjective:
	if not system.objectives.has(id):
		return null
	if not _objectives.has(id):
		_objectives[id] = ScriptObjective.new(id, system)
	return _objectives[id]


## The script object of the trigger [param id]; null if there is none.
func trigger_object(id: String) -> ScriptTrigger:
	if not _triggers.has(id):
		var t := system.find_trigger(id)
		if t == null:
			return null
		_triggers[id] = ScriptTrigger.new(t, system)
	return _triggers[id]

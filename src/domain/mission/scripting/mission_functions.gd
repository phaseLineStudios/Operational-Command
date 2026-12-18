class_name MissionFunctions
extends RefCounted
## The game's functions for scenario scripts: the mission, the radio and dialogs, what the
## player did on the table, commanders, waits and timers. Units are in [UnitFunctions].
## Each row of [constant ENTRIES] documents one function; [method call_function] runs it.

## [name, parameters, help, returns, example, group] per function.
const ENTRIES: Array[Array] = [
	[
		"time",
		"",
		"Mission seconds since the start.",
		"number",
		"if (time() > 600) { ... }",
		"Mission"
	],
	["isRunning", "", "True while the mission clock runs.", "true/false", "", "Mission"],
	["timeScale", "", "How fast the clock runs (1 is real time).", "number", "", "Mission"],
	[
		"missionState",
		"",
		'Where the mission is: "init" (before the clock first runs), "running", "paused" or "completed".',
		"text",
		"",
		"Mission"
	],
	[
		"endMission",
		"",
		"End the mission now; the outcome follows the objectives.",
		"",
		"",
		"Mission"
	],
	[
		"objective",
		"id",
		"The briefing objective with this id.",
		"Objective or null",
		'objective("bridge").complete()',
		"Mission"
	],
	["objectives", "", "Every briefing objective.", "list of Objective", "", "Mission"],
	[
		"trigger",
		"id",
		"The trigger with this id.",
		"Trigger or null",
		'trigger("ambush").activate()',
		"Mission"
	],
	[
		"radio",
		"text",
		"HQ says the text on the radio net. A unit speaks with unit(...).say(text).",
		"",
		'radio("All units, hold your positions.")',
		"Radio and dialogs"
	],
	[
		"lastRadio",
		"",
		'The player\'s last transmission in small letters; "" once every trigger has seen it.',
		"text",
		'if (lastRadio().includes("radio check")) { ... }',
		"Radio and dialogs"
	],
	[
		"showDialog",
		"text, options?",
		(
			"Show a message. Options: {pause: true} stops the clock while it is up, {wait: true}"
			+ " holds the script until it is closed, {at: pos(x, y)} points it at the map,"
			+ ' {pointAt: "%Radio"} at a table item.'
		),
		"",
		'showDialog("Welcome!", {pause: true, wait: true})',
		"Radio and dialogs"
	],
	["drawingCount", "", "Strokes the player drew on the map.", "number", "", "Player actions"],
	[
		"counterCount",
		"",
		"Unit counters the player placed on the table.",
		"number",
		"",
		"Player actions"
	],
	[
		"bridgesBuilt",
		"",
		"Bridges the player's engineers finished.",
		"number",
		"",
		"Player actions"
	],
	[
		"artilleryCalls",
		"",
		"Fire missions the player had confirmed.",
		"number",
		"",
		"Player actions"
	],
	[
		"sleep",
		"seconds",
		"Wait this many mission seconds, then go on.",
		"",
		"sleep(30)",
		"Waits and timers"
	],
	[
		"sleepReal",
		"seconds",
		"Wait this many real seconds, also while the clock stands.",
		"",
		"sleepReal(2)",
		"Waits and timers"
	],
	[
		"setTimer",
		"name, seconds, repeat?",
		(
			"Call onTimer(name) in the mission script after this many mission seconds"
			+ " (again and again with repeat true)."
		),
		"",
		'setTimer("reinforcements", 300)',
		"Waits and timers"
	],
	[
		"clearTimer",
		"name",
		"Stop the timer.",
		"",
		'clearTimer("reinforcements")',
		"Waits and timers"
	],
]

var _system_ref: WeakRef
var _system: TriggerSystem:
	get:
		var s: TriggerSystem = _system_ref.get_ref()
		return s


func _init(system: TriggerSystem) -> void:
	_system_ref = weakref(system)


## Put the docs of every function in [param host].
static func document(host: ScriptHost) -> void:
	for row in ENTRIES:
		host.add(doc(row))


## The doc of one [constant ENTRIES]-style row.
static func doc(row: Array) -> ScriptDoc:
	var name: String = row[0]
	var params: String = row[1]
	var help: String = row[2]
	var returns: String = row[3]
	var example: String = row[4]
	var d := ScriptDoc.new(name, params, help, returns, example)
	d.group = row[5]
	return d


## Run the function [param name] for [param run].
func call_function(run: ScriptRun, name: String, args: Array) -> Variant:
	var s := _system
	var arg: Variant = args[0] if args.size() > 0 else null
	match name:
		"time":
			return s.world.time_s
		"isRunning":
			return s.world.state == SimWorld.State.RUNNING
		"timeScale":
			return s.world.time_scale
		"missionState":
			return str(SimWorld.State.find_key(s.world.state)).to_lower()
		"endMission":
			s.end_requested.emit()
		"objective":
			return s.host.objective_object(ScriptValues.text(arg))
		"objectives":
			return s.objectives.ids().map(s.host.objective_object)
		"trigger":
			return s.host.trigger_object(ScriptValues.text(arg))
		"radio":
			s.radio.broadcast(ScriptValues.text(arg), null)
		"lastRadio":
			return s.last_radio_command
		"showDialog":
			return _dialog(run, args)
		"drawingCount":
			return s.drawings
		"counterCount":
			return s.counters
		"bridgesBuilt":
			return s.bridges_built
		"artilleryCalls":
			return s.artillery_calls
		"sleep", "sleepReal":
			if typeof(arg) != TYPE_INT and typeof(arg) != TYPE_FLOAT:
				return ScriptValues.fail("%s needs a number of seconds" % name)
			var seconds: float = arg
			var real := name == "sleepReal"
			run.wait = ScriptRun.Wait.REAL_TIME if real else ScriptRun.Wait.MISSION_TIME
			run.wait_until_s = (s.real_clock_s if real else s.world.time_s) + maxf(seconds, 0.0)
		"setTimer":
			var seconds: float = args[1] if args[1] is float or args[1] is int else 0.0
			var repeat := args.size() > 2 and ScriptValues.truthy(args[2])
			s.set_timer(ScriptValues.text(arg), seconds, repeat)
		"clearTimer":
			s.clear_timer(ScriptValues.text(arg))
		_:
			return CommanderFunctions.call_function(s, name, args)
	return null


func _dialog(run: ScriptRun, args: Array) -> Variant:
	var options: Dictionary = args[1] if args.size() > 1 and args[1] is Dictionary else {}
	if args.size() > 1 and not args[1] is Dictionary:
		return ScriptValues.fail("showDialog's options go in { }, e.g. {pause: true}")
	var at: Vector2 = options["at"] if options.get("at") is Vector2 else Vector2.INF
	var d := ScriptDialog.new(
		ScriptValues.text(args[0]),
		ScriptValues.truthy(options.get("pause")),
		at,
		ScriptValues.text(options["pointAt"]) if options.get("pointAt") else ""
	)
	_system.open_dialog(d)
	if ScriptValues.truthy(options.get("wait")):
		run.wait = ScriptRun.Wait.DIALOG
		run.wait_dialog = d
	return null

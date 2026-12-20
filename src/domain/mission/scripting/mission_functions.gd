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
		"text, options?",
		(
			'HQ says the text on the radio net. Options: {from: "RANGE CONTROL"} names another'
			+ ' station, {voice: "norman"} speaks in another voice. A unit speaks with'
			+ " unit(...).say(text)."
		),
		"",
		'radio("Sabre 6, radio check, over.", {from: "RANGE CONTROL", voice: "norman"})',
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
	[
		"jamRadio",
		"seconds",
		"Jam the radio net: orders are lost in the noise and calls wait. 0 ends it.",
		"",
		"jamRadio(60)",
		"Radio and dialogs"
	],
	["isJammed", "", "True while the radio net is jammed.", "true/false", "", "Radio and dialogs"],
	[
		"playSound",
		"name, options?",
		(
			"Play a sound from the game's audio folder, named without folder or ending."
			+ " Options: {loop: true} repeats it until stopSound, {volume: -6} in decibels."
		),
		"",
		'playSound("sfx_distant_artillery_impact")',
		"Sounds"
	],
	[
		"destroyBridge",
		"position",
		(
			"Destroy the bridges within 60 m of the position, as if blown: a road loses its"
			+ " stretch over the water. True if there was a bridge."
		),
		"true/false",
		"destroyBridge(pos(1850, 1420))",
		"Map"
	],
	[
		"playSound3D",
		"name, azimuth, elevation, distance, options?",
		(
			"Play a sound from a direction outside the tent: azimuth in degrees (0 north,"
			+ " 90 east), elevation in degrees above the horizon, distance in metres (further is"
			+ " quieter and duller). Options as playSound."
		),
		"",
		'playSound3D("sfx_distant_siren_air_raid", 200, 2, 3000, {loop: true})',
		"Sounds"
	],
	[
		"stopSound",
		"name",
		"Stop a sound playSound or playSound3D started.",
		"",
		'stopSound("sirens")',
		"Sounds"
	],
	["drawingCount", "", "Strokes the player drew on the map.", "number", "", "Player actions"],
	[
		"cameraMoved",
		"",
		"Metres the player moved the view over the table (W A S D keys); 1 is a short move.",
		"number",
		"",
		"Player actions"
	],
	[
		"cameraZooms",
		"",
		"Times the player zoomed the view in or out.",
		"number",
		"",
		"Player actions"
	],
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
			var o: Variant = _options(name, args)
			if o is not Dictionary:
				return o
			var opts: Dictionary = o
			var voice := ScriptValues.text(opts.get("voice", ""))
			if not voice.is_empty() and not voice in RadioVoices.ids():
				return ScriptValues.fail(
					(
						'there is no voice named "%s" (try %s, ...)'
						% [voice, ", ".join(RadioVoices.ids().slice(0, 4))]
					)
				)
			s.radio.broadcast(
				ScriptValues.text(arg), null, ScriptValues.text(opts.get("from", "")), voice
			)
		"jamRadio":
			if typeof(arg) not in [TYPE_INT, TYPE_FLOAT]:
				return ScriptValues.fail("jamRadio needs a number of seconds")
			var jam_s: float = arg
			s.radio.jam(jam_s)
		"isJammed":
			return s.radio.is_jammed()
		"playSound":
			var o: Variant = _options(name, args)
			if o is not Dictionary:
				return o
			var opts: Dictionary = o
			var volume: float = (
				opts["volume"] if typeof(opts.get("volume")) in [TYPE_INT, TYPE_FLOAT] else 0.0
			)
			if not s.sounds.play(
				ScriptValues.text(arg), ScriptValues.truthy(opts.get("loop")), volume
			):
				return ScriptValues.fail('there is no sound named "%s"' % ScriptValues.text(arg))
		"playSound3D":
			var o: Variant = _options(name, args, 4)
			if o is not Dictionary:
				return o
			var opts: Dictionary = o
			var place := Vector3.ZERO
			for i in 3:
				if typeof(args[i + 1]) not in [TYPE_INT, TYPE_FLOAT]:
					return ScriptValues.fail(
						"playSound3D needs azimuth, elevation and distance as numbers"
					)
				place[i] = args[i + 1]
			var volume: float = (
				opts["volume"] if typeof(opts.get("volume")) in [TYPE_INT, TYPE_FLOAT] else 0.0
			)
			var loop := ScriptValues.truthy(opts.get("loop"))
			if not s.sounds.play_at(ScriptValues.text(arg), place, loop, volume):
				return ScriptValues.fail('there is no sound named "%s"' % ScriptValues.text(arg))
		"stopSound":
			s.sounds.stop(ScriptValues.text(arg))
		"destroyBridge":
			if arg is not Vector2:
				return ScriptValues.fail("destroyBridge needs a position, e.g. pos(1850, 1420)")
			var at: Vector2 = arg
			return EngineerSystem.destroy_bridges(s.world, at)
		"lastRadio":
			return s.last_radio_command
		"showDialog":
			return _dialog(run, args)
		"drawingCount":
			return s.drawings
		"counterCount":
			return s.counters
		"cameraMoved":
			return s.camera_moved_m
		"cameraZooms":
			return s.camera_zooms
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


# The options in { } after the first argument of [param fn_name]; {} when there are none, a
# script failure when they are not in { }.
func _options(fn_name: String, args: Array, at := 1) -> Variant:
	if args.size() <= at:
		return {}
	if args[at] is Dictionary:
		return args[at]
	return ScriptValues.fail("%s's options go in { }, e.g. {loop: true}" % fn_name)


func _dialog(run: ScriptRun, args: Array) -> Variant:
	var o: Variant = _options("showDialog", args)
	if o is not Dictionary:
		return o
	var options: Dictionary = o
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

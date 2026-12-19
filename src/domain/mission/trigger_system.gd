class_name TriggerSystem
extends RefCounted
## Runs a scenario's scripts: the mission script (top level at load, event handlers when
## their event happens) and each trigger's three boxes; keeps globals, dialogs, timers and
## table counts. Scripts compile at load ([member problems]; a box with problems does not
## run). [method evaluate] runs every mission tick, and every frame while the clock stands.

## [param trigger] activated.
signal trigger_activated(trigger: ScenarioTrigger)
## [param trigger] deactivated.
signal trigger_deactivated(trigger: ScenarioTrigger)
## [param dialog] is now the one on screen.
signal dialog_opened(dialog: ScriptDialog)
## [param dialog] was closed (by the player or not); the next one, if any, is already open.
signal dialog_closed(dialog: ScriptDialog)
## A script asked to end the mission.
signal end_requested
## A script stopped on a mistake while running.
signal script_failed(label: String, message: String)

const _PRESENCE := {
	ScenarioTrigger.Presence.PLAYER_INSIDE: ["player", true],
	ScenarioTrigger.Presence.FRIEND_INSIDE: ["friend", true],
	ScenarioTrigger.Presence.ENEMY_INSIDE: ["enemy", true],
	ScenarioTrigger.Presence.PLAYER_NOT_INSIDE: ["player", false],
	ScenarioTrigger.Presence.FRIEND_NOT_INSIDE: ["friend", false],
	ScenarioTrigger.Presence.ENEMY_NOT_INSIDE: ["enemy", false],
}

var objectives: MissionObjectives
var radio: RadioNet
## Set by the mission, for the commander functions.
var tasks: TaskSystem
var commanders: Dictionary[Stance.Side, Commander] = {}
var host: MissionHost
## The mission script's globals by name; shared by every script.
var globals: Dictionary = {}
## Real seconds since the mission loaded; drives sleepReal.
var real_clock_s: float = 0.0
## Lower-case last transmission; triggers see it as soon as it is heard, then it is cleared.
var last_radio_command: String = ""
## Sounds scripts play, for the table to hear.
var sounds := ScriptSounds.new()
## Map strokes and table counters (set by the table); their events fire only when they rise.
var drawings: int = 0:
	set(v):
		var more := v > drawings
		drawings = v
		if more:
			fire_event("onDrawing", [v])
var counters: int = 0:
	set(v):
		var more := v > counters
		counters = v
		if more:
			fire_event("onCounterPlaced", [v])
## How the player used the view (set by the table): metres moved and zoom steps.
var camera_moved_m := 0.0
var camera_zooms := 0
var bridges_built: int = 0
var artillery_calls: int = 0
## "mission script: line N: ..." / "trigger <id> <box>: line N: ..." for every mistake.
var problems: PackedStringArray = []
## True once the clock first ran (onMissionStart went off).
var started := false
var world: SimWorld:
	get:
		var w: SimWorld = _world_ref.get_ref()
		return w

var _world_ref: WeakRef
var _triggers: Array[ScenarioTrigger] = []
var _mission: ScriptCode
var _conditions: Array[ScriptCode] = []
var _on_activate: Array[ScriptCode] = []
var _on_deactivate: Array[ScriptCode] = []
var _active: Array[bool] = []
var _has_run: Array[bool] = []
var _true_for_s: Array[float] = []
var _runs: Array[ScriptRun] = []
var _dialogs: Array[ScriptDialog] = []
var _paused_world := false
# name -> [mission time it goes off, repeat interval (0: once)]
var _timers: Dictionary[String, Array] = {}


func _init(
	p_world: SimWorld, scenario: ScenarioData, p_objectives: MissionObjectives, p_radio: RadioNet
) -> void:
	_world_ref = weakref(p_world)
	objectives = p_objectives
	radio = p_radio
	host = MissionHost.new(scenario, self)
	host.rng = p_world.rng
	_triggers = scenario.triggers
	_load(scenario)
	MissionEvents.connect_all(self, p_world)
	p_world.events.engineer_task_completed.connect(_on_engineer_done)
	p_world.events.fire_mission_confirmed.connect(_on_fire_mission)
	radio.transmission_heard.connect(_on_transmission)
	radio.custom_command_heard.connect(_on_custom_command)
	_start(ScriptRun.new(_mission, host, "mission script", globals))
	if p_world.state == SimWorld.State.RUNNING:  # a world that is already running
		started = true
		fire_event("onMissionStart", [])


## Check every trigger and timer. [param dt] is the mission time passed since the last check
## (0 while the clock stands); conditions must hold that long to pass a trigger's duration.
func evaluate(dt: float) -> void:
	for i in _triggers.size():
		var t := _triggers[i]
		if t.run_once and _has_run[i]:
			continue
		var ok := _presence(t) and _condition(i)
		_true_for_s[i] = _true_for_s[i] + dt if ok else 0.0
		if not _active[i] and ok and _true_for_s[i] >= t.require_duration_s:
			_activate(i)
		elif _active[i] and not ok:
			_active[i] = false
			_start_box(_on_deactivate[i], i, "on deactivate")
			trigger_deactivated.emit(t)
			fire_event("onTriggerDeactivated", [host.trigger_object(t.id)])
	for name: String in _timers.keys():
		var timer: Array = _timers[name]
		var due: float = timer[0]
		var every: float = timer[1]
		if world.time_s >= due:
			if every > 0.0:
				timer[0] = due + every
			else:
				_timers.erase(name)
			fire_event("onTimer", [name])
	last_radio_command = ""
	resume_ready()


## Activate the trigger [param trigger_id] now, whatever its condition; false if it is
## unknown, already active or used up.
func activate(trigger_id: String) -> bool:
	for i in _triggers.size():
		if _triggers[i].id == trigger_id and not _active[i]:
			if _triggers[i].run_once and _has_run[i]:
				return false
			_activate(i)
			return true
	return false


## Run the mission script's handler of [param event] (if it has one) with [param args].
func fire_event(event: String, args: Array) -> void:
	var fn: ScriptFunction = _mission.functions.get(event) if _mission else null
	if fn == null:
		return
	var take := args.slice(0, fn.params.size())
	_start(ScriptRun.new(_mission, host, "mission script %s" % event, globals, fn, take))


## Go off in [param seconds] mission seconds (again every [param seconds] with
## [param repeat]), calling onTimer([param name]).
func set_timer(name: String, seconds: float, repeat: bool) -> void:
	_timers[name] = [world.time_s + maxf(seconds, 0.0), maxf(seconds, 0.1) if repeat else 0.0]


func clear_timer(name: String) -> void:
	_timers.erase(name)


## The mission ended: its handler runs, and no script goes on.
func mission_ended() -> void:
	fire_event("onMissionEnd", [])
	_runs.clear()


## Move the real clock on and continue scripts whose wait is over.
func update(real_dt: float) -> void:
	real_clock_s += real_dt
	resume_ready()


## Continue every stopped script whose wait is over.
func resume_ready() -> void:
	for run: ScriptRun in _runs.duplicate():
		if _ready(run):
			_resume(run)
	_runs = _runs.filter(func(r: ScriptRun) -> bool: return not r.is_done())


## True while a script is waiting or a dialog is up.
func busy() -> bool:
	return not _runs.is_empty() or not _dialogs.is_empty()


## Queue [param d]; it opens at once if no other dialog is up.
func open_dialog(d: ScriptDialog) -> void:
	_dialogs.append(d)
	if _dialogs.size() == 1:
		_show(d)


## The dialog on screen, or null.
func current_dialog() -> ScriptDialog:
	return _dialogs.front() if not _dialogs.is_empty() else null


## Close the dialog on screen; scripts waiting on it go on, and the next one opens.
func close_dialog() -> void:
	if _dialogs.is_empty():
		return
	var d: ScriptDialog = _dialogs.pop_front()
	d.closed = true
	if _paused_world and (_dialogs.is_empty() or not _dialogs[0].pauses):
		_paused_world = false
		world.resume()
	if not _dialogs.is_empty():
		_show(_dialogs[0])
	dialog_closed.emit(d)
	fire_event("onDialogClosed", [d.text])
	resume_ready()


## True if the trigger [param trigger_id] is active.
func is_active(trigger_id: String) -> bool:
	var i := _triggers.find(find_trigger(trigger_id))
	return i >= 0 and _active[i]


## The trigger [param trigger_id]; null if there is none.
func find_trigger(trigger_id: String) -> ScenarioTrigger:
	for t in _triggers:
		if t.id == trigger_id:
			return t
	return null


## The unit with callsign or id [param name]; null if there is none.
func find_unit(name: String) -> SimUnit:
	return world.unit(name) if world.unit(name) else world.unit_by_callsign(name)


## True if [param p] is inside the area at [param center_m] with [param size_m]; a circle's
## diameter is the larger side.
static func inside(p: Vector2, center_m: Vector2, size_m: Vector2, circle: bool) -> bool:
	if circle:
		return p.distance_to(center_m) <= maxf(size_m.x, size_m.y) * 0.5
	var half := size_m * 0.5
	return absf(p.x - center_m.x) <= half.x and absf(p.y - center_m.y) <= half.y


## Compile every script of [param scenario] once against [param p_host]: [code]{"mission",
## "conditions", "on_activate", "on_deactivate"}[/code] ([ScriptCode]s, the last three one
## per trigger) and [code]"problems"[/code]. The scenario editor checks with this.
static func compile(scenario: ScenarioData, p_host: ScriptHost) -> Dictionary:
	var found := PackedStringArray()
	var mission := ScriptCompiler.compile(scenario.mission_script, p_host, null, true)
	for p in mission.problems:
		found.append("mission script: %s" % p)
	var out := {"mission": mission, "conditions": [], "on_activate": [], "on_deactivate": []}
	for t in scenario.triggers:
		for part: Array in [
			["conditions", t.condition_expr, "condition"],
			["on_activate", t.on_activate_expr, "on activate"],
			["on_deactivate", t.on_deactivate_expr, "on deactivate"],
		]:
			var source: String = part[1]
			var code := ScriptCompiler.compile(source, p_host, mission)
			(out[part[0]] as Array).append(code)
			for p in code.problems:
				found.append("trigger %s %s: %s" % [t.id, part[2], p])
	for c in scenario.custom_commands:
		if c.trigger_id != "" and scenario.find_trigger(c.trigger_id) == null:
			found.append("custom command '%s': no trigger '%s'" % [c.keyword, c.trigger_id])
	out["problems"] = found
	return out


func _load(scenario: ScenarioData) -> void:
	var compiled := compile(scenario, host)
	problems = compiled["problems"]
	_mission = compiled["mission"]
	var conditions: Array = compiled["conditions"]
	var on_activate: Array = compiled["on_activate"]
	var on_deactivate: Array = compiled["on_deactivate"]
	_conditions.assign(conditions)
	_on_activate.assign(on_activate)
	_on_deactivate.assign(on_deactivate)
	for t in _triggers:
		_active.append(false)
		_has_run.append(false)
		_true_for_s.append(0.0)
	for p in problems:
		Log.warn("triggers", "%s: %s" % [scenario.id, p])


func _condition(i: int) -> bool:
	var code := _conditions[i]
	if not code.problems.is_empty():  # reported when the mission loaded
		return false
	if code.is_empty():
		return true
	var label := "trigger %s condition" % _triggers[i].id
	var run := ScriptRun.evaluate(code, host, label, globals, _box_context(i))
	if run.error != "":
		_report(run)
		return false
	return ScriptValues.truthy(run.result)


func _activate(i: int) -> void:
	var t := _triggers[i]
	_active[i] = true
	if t.run_once:
		_has_run[i] = true
	_start_box(_on_activate[i], i, "on activate")
	trigger_activated.emit(t)
	fire_event("onTriggerActivated", [host.trigger_object(t.id)])


func _start_box(code: ScriptCode, i: int, box: String) -> void:
	if code.is_empty() or not code.problems.is_empty():
		return
	var run := ScriptRun.new(code, host, "trigger %s %s" % [_triggers[i].id, box], globals)
	run.context = _box_context(i)
	_start(run)


func _box_context(i: int) -> Dictionary:
	return {"thisTrigger": host.trigger_object(_triggers[i].id)}


func _start(run: ScriptRun) -> void:
	if run.error != "":
		_report(run)
		return
	_resume(run)
	if not run.is_done():
		_runs.append(run)


func _resume(run: ScriptRun) -> void:
	run.resume()
	if run.error != "":
		_report(run)


func _report(run: ScriptRun) -> void:
	Log.warn("triggers", "%s: %s" % [run.label, run.error])
	script_failed.emit(run.label, run.error)


func _ready(run: ScriptRun) -> bool:
	match run.wait:
		ScriptRun.Wait.MISSION_TIME:
			return world.time_s >= run.wait_until_s
		ScriptRun.Wait.REAL_TIME:
			return real_clock_s >= run.wait_until_s
		ScriptRun.Wait.DIALOG:
			return (run.wait_dialog as ScriptDialog).closed
	return true


func _show(d: ScriptDialog) -> void:
	if d.pauses and world.state == SimWorld.State.RUNNING:
		world.pause()
		_paused_world = true
	dialog_opened.emit(d)


func _presence(t: ScenarioTrigger) -> bool:
	if t.presence == ScenarioTrigger.Presence.NONE:
		return true
	var circle := t.shape == ScenarioTrigger.Shape.CIRCLE
	var counts := {"friend": 0, "enemy": 0, "player": 0}
	for u in world.units:
		if u.is_active() and TriggerSystem.inside(u.position_m, t.center_m, t.size_m, circle):
			counts["friend" if u.side == Stance.Side.FRIEND else "enemy"] += 1
			counts["player"] += int(u.playable)
	var rule: Array = _PRESENCE[t.presence]  # [who is counted, whether they must be inside]
	return (counts[rule[0]] > 0) == rule[1]


func _on_engineer_done(task: EngineerTask) -> void:
	if task.kind == EngineerTask.Kind.BRIDGE and task.succeeded:
		bridges_built += 1


func _on_fire_mission(m: FireMission) -> void:
	if m.unit.playable:  # the player's calls, not allied guns run by the commander
		artillery_calls += 1


func _on_transmission(text: String, _orders: Array[RadioOrder]) -> void:
	last_radio_command = text.to_lower().strip_edges()
	fire_event("onRadio", [last_radio_command])
	evaluate(0.0)  # at once, so a second transmission in the same frame cannot hide it


func _on_custom_command(command: CustomCommand, _text: String) -> void:
	if command.trigger_id != "":
		activate(command.trigger_id)

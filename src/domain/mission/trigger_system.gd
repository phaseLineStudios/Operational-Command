class_name TriggerSystem
extends RefCounted
## Runs a scenario's triggers: checks each one's area and condition, runs its scripts when it
## activates or deactivates, and keeps what scripts share (globals, dialogs, counts).
##
## Every script is checked when the mission loads; [member problems] lists what is wrong.
## [method evaluate] runs once per mission tick, and every frame while the clock stands
## (so the briefing and tutorial work before the player starts the clock).

## [param trigger] activated.
signal trigger_activated(trigger: ScenarioTrigger)
## [param trigger] deactivated.
signal trigger_deactivated(trigger: ScenarioTrigger)
## [param dialog] is now the one on screen.
signal dialog_opened(dialog: ScriptDialog)
## A script asked to end the mission.
signal end_requested

## Names a trigger's scripts can read besides their locals and the globals.
const CONTEXT_NAMES: Array[String] = [
	"trigger_id",
	"title",
	"center",
	"size",
	"presence_ok",
	"count_friend",
	"count_enemy",
	"count_player",
	"units_friend",
	"units_enemy",
	"units_player",
]

var objectives: MissionObjectives
var radio: RadioNet
## Set by the mission, for the commander functions.
var tasks: TaskSystem
var commanders: Dictionary[Stance.Side, Commander] = {}
var api: TriggerApi
## Values scripts share, by name.
var globals: Dictionary = {}
## Real seconds since the mission loaded; drives sleep_ui.
var real_clock_s: float = 0.0
## Lower-case text of the last transmission; triggers are checked as soon as it is heard,
## then it is cleared.
var last_radio_command: String = ""
## Strokes on the map and counters on the table; set by the HQ table.
var drawings: int = 0
var counters: int = 0
var bridges_built: int = 0
var artillery_calls: int = 0
## "trigger <id> <script>: line N: ..." for everything wrong in the scenario's scripts.
var problems: PackedStringArray = []
## The run executing right now, for sleep and dialogs; null between runs.
var current_run: ScriptRun = null
## The trigger context while a condition is checked.
var condition_context: Dictionary = {}
var world: SimWorld:
	get:
		var w: SimWorld = _world_ref.get_ref()
		return w

var _world_ref: WeakRef
var _triggers: Array[ScenarioTrigger] = []
var _conditions: Array[ScriptProgram] = []
var _on_activate: Array[ScriptProgram] = []
var _on_deactivate: Array[ScriptProgram] = []
var _active: Array[bool] = []
var _has_run: Array[bool] = []
var _true_for_s: Array[float] = []
var _runs: Array[ScriptRun] = []
var _dialogs: Array[ScriptDialog] = []
var _paused_world := false


func _init(
	p_world: SimWorld, scenario: ScenarioData, p_objectives: MissionObjectives, p_radio: RadioNet
) -> void:
	_world_ref = weakref(p_world)
	objectives = p_objectives
	radio = p_radio
	api = TriggerApi.new(self)
	_triggers = scenario.triggers
	_load(scenario)
	p_world.events.engineer_task_completed.connect(_on_engineer_done)
	p_world.events.fire_mission_confirmed.connect(_on_fire_mission)
	radio.transmission_heard.connect(_on_transmission)
	radio.custom_command_heard.connect(_on_custom_command)


## Check every trigger. [param dt] is the mission time passed since the last check
## (0 while the clock stands); conditions must hold that long to pass a trigger's duration.
func evaluate(dt: float) -> void:
	for i in _triggers.size():
		var t := _triggers[i]
		if t.run_once and _has_run[i]:
			continue
		var ctx := _context(t)
		var ok: bool = ctx["presence_ok"]
		if ok:
			condition_context = ctx
			ok = ScriptRun.check(_conditions[i], api, ctx)
			condition_context = {}
		_true_for_s[i] = _true_for_s[i] + dt if ok else 0.0
		if not _active[i] and ok and _true_for_s[i] >= t.require_duration_s:
			_activate(i, ctx)
		elif _active[i] and not ok:
			_active[i] = false
			_start(_on_deactivate[i], "trigger %s (on_deactivate)" % t.id, ctx)
			trigger_deactivated.emit(t)
	last_radio_command = ""
	resume_ready()


## Activate the trigger [param trigger_id] now, whatever its condition; false if it is
## unknown, already active or used up.
func activate(trigger_id: String) -> bool:
	for i in _triggers.size():
		if _triggers[i].id == trigger_id and not _active[i]:
			if _triggers[i].run_once and _has_run[i]:
				return false
			_activate(i, _context(_triggers[i]))
			return true
	return false


## Move the real clock on and continue scripts whose wait is over.
func update(real_dt: float) -> void:
	real_clock_s += real_dt
	resume_ready()


## Continue every stopped script whose wait is over.
func resume_ready() -> void:
	for run: ScriptRun in _runs.duplicate():
		if _ready(run):
			_step(run)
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
	resume_ready()


## True if the trigger [param trigger_id] is active.
func is_active(trigger_id: String) -> bool:
	for i in _triggers.size():
		if _triggers[i].id == trigger_id:
			return _active[i]
	return false


## True if [param p] is inside the area at [param center_m] with [param size_m]; a circle's
## diameter is the larger side.
static func inside(p: Vector2, center_m: Vector2, size_m: Vector2, circle: bool) -> bool:
	if circle:
		return p.distance_to(center_m) <= maxf(size_m.x, size_m.y) * 0.5
	var half := size_m * 0.5
	return absf(p.x - center_m.x) <= half.x and absf(p.y - center_m.y) <= half.y


func _activate(i: int, ctx: Dictionary) -> void:
	var t := _triggers[i]
	_active[i] = true
	if t.run_once:
		_has_run[i] = true
	_start(_on_activate[i], "trigger %s (on_activate)" % t.id, ctx)
	trigger_activated.emit(t)


func _start(program: ScriptProgram, label: String, ctx: Dictionary) -> void:
	if program.is_empty():
		return
	var run := ScriptRun.new(program, label, ctx)
	_step(run)
	if not run.is_done():
		_runs.append(run)


func _step(run: ScriptRun) -> void:
	for k: String in globals:
		if not CONTEXT_NAMES.has(k):
			run.context[k] = globals[k]
	current_run = run
	run.resume(api)
	current_run = null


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


func _context(t: ScenarioTrigger) -> Dictionary:
	var friend: Array[String] = []
	var enemy: Array[String] = []
	var player: Array[String] = []
	var circle := t.shape == ScenarioTrigger.Shape.CIRCLE
	for u in world.units:
		if (
			not u.is_active()
			or not TriggerSystem.inside(u.position_m, t.center_m, t.size_m, circle)
		):
			continue
		(friend if u.side == Stance.Side.FRIEND else enemy).append(u.id)
		if u.playable:
			player.append(u.id)
	var ctx := {
		"trigger_id": t.id,
		"title": t.title,
		"center": t.center_m,
		"size": t.size_m,
		"count_friend": friend.size(),
		"count_enemy": enemy.size(),
		"count_player": player.size(),
		"units_friend": friend,
		"units_enemy": enemy,
		"units_player": player,
	}
	ctx["presence_ok"] = _presence(t.presence, ctx)
	for k: String in globals:
		if not ctx.has(k):
			ctx[k] = globals[k]
	return ctx


static func _presence(p: ScenarioTrigger.Presence, ctx: Dictionary) -> bool:
	var friend: int = ctx["count_friend"]
	var enemy: int = ctx["count_enemy"]
	var player: int = ctx["count_player"]
	match p:
		ScenarioTrigger.Presence.PLAYER_INSIDE:
			return player > 0
		ScenarioTrigger.Presence.FRIEND_INSIDE:
			return friend > 0
		ScenarioTrigger.Presence.ENEMY_INSIDE:
			return enemy > 0
		ScenarioTrigger.Presence.PLAYER_NOT_INSIDE:
			return player == 0
		ScenarioTrigger.Presence.FRIEND_NOT_INSIDE:
			return friend == 0
		ScenarioTrigger.Presence.ENEMY_NOT_INSIDE:
			return enemy == 0
	return true


func _load(scenario: ScenarioData) -> void:
	var compiled := compile(scenario, api.function_names(), objectives.ids())
	problems = compiled["problems"]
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


## Parse every trigger script of [param scenario] once: [code]{"conditions",
## "on_activate", "on_deactivate"}[/code] (a [ScriptProgram] per trigger) and
## [code]"problems"[/code]. [param functions] are the script functions there are,
## [param objective_ids] the objectives scripts may name. The scenario editor checks with this.
static func compile(
	scenario: ScenarioData, functions: PackedStringArray, objective_ids: Array[String]
) -> Dictionary:
	var names := PackedStringArray(CONTEXT_NAMES)
	var all_source := ""
	for t in scenario.triggers:
		all_source += "\n".join([t.condition_expr, t.on_activate_expr, t.on_deactivate_expr])
	var keys := RegEx.create_from_string('set_global\\(\\s*"(\\w+)"')
	for m in keys.search_all(all_source):
		if m.get_string(1) not in names:
			names.append(m.get_string(1))
	var out := {
		"conditions": [], "on_activate": [], "on_deactivate": [], "problems": PackedStringArray()
	}
	var found := PackedStringArray()
	for t in scenario.triggers:
		var parts := {
			"conditions": t.condition_expr,
			"on_activate": t.on_activate_expr,
			"on_deactivate": t.on_deactivate_expr,
		}
		for part: String in parts:
			var src: String = parts[part]
			var p := ScriptProgram.new(src, functions, names)
			(out[part] as Array).append(p)
			var label := "condition" if part == "conditions" else part
			for issue in p.problems:
				found.append("trigger %s %s: %s" % [t.id, label, issue])
		var condition: ScriptProgram = (out["conditions"] as Array)[-1]
		for s in condition.statements:
			if s.kind != ScriptProgram.Kind.EXPRESSION:
				found.append("trigger %s condition: line %d: only expressions" % [t.id, s.line])
	var ids := RegEx.create_from_string('(?:complete|fail|set)_objective\\(\\s*"(\\w+)"')
	for m in ids.search_all(all_source):
		if not m.get_string(1) in objective_ids:
			found.append("no objective '%s'" % m.get_string(1))
	for c in scenario.custom_commands:
		if c.trigger_id != "" and scenario.find_trigger(c.trigger_id) == null:
			found.append("custom command '%s': no trigger '%s'" % [c.keyword, c.trigger_id])
	out["problems"] = found
	return out


func _on_engineer_done(task: EngineerTask) -> void:
	if task.kind == EngineerTask.Kind.BRIDGE and task.succeeded:
		bridges_built += 1


func _on_fire_mission(m: FireMission) -> void:
	if m.unit.playable:  # the player's calls, not allied guns run by the commander
		artillery_calls += 1


func _on_transmission(text: String, _orders: Array[RadioOrder]) -> void:
	last_radio_command = text.to_lower().strip_edges()
	evaluate(0.0)  # at once, so a second transmission in the same frame cannot hide it


func _on_custom_command(command: CustomCommand, _text: String) -> void:
	if command.trigger_id != "":
		activate(command.trigger_id)

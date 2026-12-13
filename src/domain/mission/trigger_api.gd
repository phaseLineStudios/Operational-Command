class_name TriggerApi
extends TriggerQueries
## The functions trigger scripts may call, with the unit and area questions of
## [TriggerQueries]. Every public method is a script function; [ScriptProgram] refuses any
## other call.

#region Mission state


## Mission seconds since start.
func time_s() -> float:
	return _system.world.time_s


func is_paused() -> bool:
	return _system.world.state == SimWorld.State.PAUSED


func is_running() -> bool:
	return _system.world.state == SimWorld.State.RUNNING


func time_scale() -> float:
	return _system.world.time_scale


## "INIT", "RUNNING", "PAUSED" or "COMPLETED".
func sim_state() -> String:
	var s: String = SimWorld.State.find_key(_system.world.state)
	return s


## End the mission now; the outcome follows the objectives.
func end_mission() -> void:
	_system.end_requested.emit()


#endregion
#region Objectives


func complete_objective(id: String) -> void:
	_system.objectives.set_state(id, MissionObjectives.State.SUCCESS)


func fail_objective(id: String) -> void:
	_system.objectives.set_state(id, MissionObjectives.State.FAILED)


## Set an objective to 0 (pending), 1 (completed) or 2 (failed).
func set_objective(id: String, state: int) -> void:
	_system.objectives.set_state(id, clampi(state, 0, 2) as MissionObjectives.State)


## 0 (pending), 1 (completed) or 2 (failed).
func objective_state(id: String) -> int:
	return _system.objectives.state(id)


#endregion
#region Radio and globals


## Put [param msg] on the radio net. [param unit_say] (a callsign) speaks it in that unit's
## voice; otherwise HQ does. [param _level] is kept for old scripts.
func radio(msg: String, _level: String = "info", unit_say: String = "") -> void:
	_system.radio.broadcast(msg, _find(unit_say) if unit_say != "" else null)


## The last radio transmission, lower case; "" once every trigger has seen it.
func last_radio_command() -> String:
	return _system.last_radio_command


func get_global(key: String, default: Variant = null) -> Variant:
	return _system.globals.get(key, default)


func set_global(key: String, value: Variant) -> void:
	_system.globals[key] = value


func has_global(key: String) -> bool:
	return _system.globals.has(key)


#endregion
#region Table and dialogs


## Show [param text]; [param pause_game] pauses the mission while it is up, [param position_m]
## points it at the map, [param block] holds the script until it is closed.
func show_dialog(
	text: String, pause_game: bool = false, position_m: Variant = null, block: bool = false
) -> void:
	var at: Vector2 = position_m if position_m is Vector2 else Vector2.INF
	_dialog(ScriptDialog.new(text, pause_game, at, ""), block)


## A tutorial dialog pointing at the HQ table item [param node_identifier] (e.g.
## "%Radio"); it pauses the mission.
func tutorial_dialog(text: String, node_identifier: String = "", block: bool = true) -> void:
	_dialog(ScriptDialog.new(text, true, Vector2.INF, node_identifier), block)


func has_drawn() -> bool:
	return _system.drawings > 0


## Strokes drawn on the map.
func get_drawing_count() -> int:
	return _system.drawings


func has_created_counter() -> bool:
	return _system.counters > 0


## Unit counters placed on the table.
func get_counter_count() -> int:
	return _system.counters


func has_built_bridge() -> bool:
	return _system.bridges_built > 0


func get_bridges_built() -> int:
	return _system.bridges_built


## True once the player's side had a fire mission confirmed.
func has_called_artillery() -> bool:
	return _system.artillery_calls > 0


func get_artillery_calls() -> int:
	return _system.artillery_calls


#endregion
#region Commanders


## Set the posture of [param side] ("FRIEND" or "ENEMY"): "defend", "attack", "delay" or
## "screen". False if either name is unknown.
func set_posture(side: String, posture: String) -> bool:
	var c := _commander(side)
	var p: int = CommanderIntent.Posture.keys().find(posture.to_upper())
	if c == null or p < 0:
		return false
	c.intent.posture = p as CommanderIntent.Posture
	c.replan(true)
	return true


## Give [param side]'s commander an area: [param kind] "hold", "take" or "fall_back".
func add_commander_area(
	side: String, kind: String, center_m: Vector2, radius_m: float = 200.0, name: String = ""
) -> bool:
	var c := _commander(side)
	var k: int = IntentArea.Kind.keys().find(kind.to_upper())
	if c == null or k < 0:
		return false
	var a := IntentArea.new()
	a.kind = k as IntentArea.Kind
	a.center_m = center_m
	a.radius_m = radius_m
	a.name = name
	c.intent.areas.append(a)
	c.replan()
	return true


## Remove [param side]'s commander areas of [param kind] ("" for all).
func clear_commander_areas(side: String, kind: String = "") -> void:
	var c := _commander(side)
	if c == null:
		return
	c.intent.areas = c.intent.areas.filter(
		func(a: IntentArea) -> bool:
			return kind != "" and IntentArea.Kind.find_key(a.kind) != kind.to_upper()
	)
	c.replan()


## Hand a non-player unit to its side's commander now; its remaining tasks are dropped.
func give_to_commander(id_or_callsign: String) -> bool:
	var u := _find(id_or_callsign)
	var c: Commander = _system.commanders.get(u.side) if u else null
	if c == null or u.playable:
		return false
	var r := _system.tasks.runner_for(u)
	if r:
		r.cancel()
	c.give(u)
	return true


## Take a unit from its side's commander; it holds where it is until told otherwise.
func take_from_commander(id_or_callsign: String) -> bool:
	var u := _find(id_or_callsign)
	var c: Commander = _system.commanders.get(u.side) if u else null
	if c == null:
		return false
	c.withhold(u)
	return true


#endregion
#region Values and waits


func vec2(x: float, y: float) -> Vector2:
	return Vector2(x, y)


func vec3(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


func color(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color(r, g, b, a)


func rect2(x: float, y: float, width: float, height: float) -> Rect2:
	return Rect2(x, y, width, height)


## Go on with the script after [param duration_s] mission seconds.
func sleep(duration_s: float) -> void:
	var run := _system.current_run
	if run:
		run.wait = ScriptRun.Wait.MISSION_TIME
		run.wait_until_s = _system.world.time_s + maxf(duration_s, 0.0)


## Go on with the script after [param duration_s] real seconds, also while paused.
func sleep_ui(duration_s: float) -> void:
	var run := _system.current_run
	if run:
		run.wait = ScriptRun.Wait.REAL_TIME
		run.wait_until_s = _system.real_clock_s + maxf(duration_s, 0.0)


#endregion


func _commander(side: String) -> Commander:
	var s: int = Stance.Side.keys().find(side.to_upper())
	return _system.commanders.get(s) if s >= 0 else null


func _dialog(d: ScriptDialog, block: bool) -> void:
	_system.open_dialog(d)
	var run := _system.current_run
	if block and run:
		run.wait = ScriptRun.Wait.DIALOG
		run.wait_dialog = d

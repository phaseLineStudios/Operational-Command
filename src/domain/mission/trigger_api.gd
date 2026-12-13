class_name TriggerApi
extends RefCounted
## The functions trigger scripts may call. Every public method here is a script function;
## [ScriptProgram] refuses any other call.
##
## Units are named by id or callsign. Positions are map metres.

var _system_ref: WeakRef
var _system: TriggerSystem:
	get:
		var s: TriggerSystem = _system_ref.get_ref()
		return s


func _init(system: TriggerSystem) -> void:
	_system_ref = weakref(system)


## The names of every script function.
func function_names() -> PackedStringArray:
	var out := PackedStringArray()
	var script: Script = get_script()
	for m: Dictionary in script.get_script_method_list():
		var n: String = m["name"]
		if not n.begins_with("_") and n != "function_names":
			out.append(n)
	return out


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
#region Units


## The unit as a dictionary (id, callsign, side, aff, role, playable, position_m,
## strength, dead), or {} if there is none.
func unit(id_or_callsign: String) -> Dictionary:
	var u := _find(id_or_callsign)
	return TriggerApi.snapshot(u) if u else {}


## The callsign of the first player unit with deployment [param role], or "".
func find_callsign_by_role(role: String) -> String:
	for u in _system.world.units:
		if u.playable and u.template.role == role:
			return u.callsign
	return ""


func is_unit_destroyed(id_or_callsign: String) -> bool:
	var u := _find(id_or_callsign)
	return u != null and not u.is_active()


## True while the unit sees an enemy.
func is_unit_in_combat(id_or_callsign: String) -> bool:
	var u := _find(id_or_callsign)
	return u != null and not _system.world.spotting.targets_of(u).is_empty()


## The unit's position, or null.
func get_unit_position(id_or_callsign: String) -> Variant:
	var u := _find(id_or_callsign)
	return u.position_m if u else null


## The unit's grid reference with [param digits] digits, or "".
func get_unit_grid(id_or_callsign: String, digits: int = 6) -> String:
	var u := _find(id_or_callsign)
	return MapGrid.to_reference(u.position_m, _system.world.terrain_data, digits) if u else ""


## Soldiers or vehicles left.
func get_unit_strength(id_or_callsign: String) -> float:
	var u := _find(id_or_callsign)
	return u.strength if u else 0.0


## Set the unit's fuel to [param fuel_pct] percent; false if there is no such unit.
func set_unit_fuel(id_or_callsign: String, fuel_pct: float) -> bool:
	var u := _find(id_or_callsign)
	if u == null:
		return false
	u.fuel = clampf(fuel_pct, 0.0, 100.0) / 100.0 * SimUnit.FUEL_CAPACITY
	return true


## Active units of "friend", "enemy", "player" or "any" in an area ("rect" or "circle").
func units_in_area(
	affiliation: String, center_m: Vector2, size_m: Vector2, shape: String = "rect"
) -> Array:
	var circle := shape.to_lower() == "circle"
	var out := []
	for u in _system.world.units:
		if not u.is_active() or not TriggerSystem.inside(u.position_m, center_m, size_m, circle):
			continue
		var take := false
		match affiliation.to_lower():
			"friend":
				take = u.side == Stance.Side.FRIEND
			"enemy":
				take = u.side == Stance.Side.ENEMY
			"player":
				take = u.playable
			"any":
				take = true
		if take:
			out.append(TriggerApi.snapshot(u))
	return out


func count_in_area(
	affiliation: String, center_m: Vector2, size_m: Vector2, shape: String = "rect"
) -> int:
	return units_in_area(affiliation, center_m, size_m, shape).size()


#endregion
#region The running trigger's area


## Ids of friendly units in the running trigger's area.
func triggering_units_friend() -> Array:
	return _context_list("units_friend")


func triggering_units_enemy() -> Array:
	return _context_list("units_enemy")


func triggering_units_player() -> Array:
	return _context_list("units_player")


## The first id of [method triggering_units_friend], or "".
func triggering_unit_friend() -> String:
	var a := triggering_units_friend()
	return a[0] if not a.is_empty() else ""


func triggering_unit_enemy() -> String:
	var a := triggering_units_enemy()
	return a[0] if not a.is_empty() else ""


func triggering_unit_player() -> String:
	var a := triggering_units_player()
	return a[0] if not a.is_empty() else ""


## True if the unit is in the running trigger's area.
func is_unit_in_trigger_area(id_or_callsign: String) -> bool:
	var u := _find(id_or_callsign)
	if u == null:
		return false
	return (
		u.id in triggering_units_friend()
		or u.id in triggering_units_enemy()
		or u.id in triggering_units_player()
	)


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


## [param u] as the dictionary [method unit] returns.
static func snapshot(u: SimUnit) -> Dictionary:
	return {
		"id": u.id,
		"callsign": u.callsign,
		"side": Stance.Side.find_key(u.side),
		"aff": 0 if u.side == Stance.Side.FRIEND else 1,
		"role": u.template.role,
		"playable": u.playable,
		"position_m": u.position_m,
		"strength": u.strength,
		"dead": not u.is_active(),
	}


func _find(id_or_callsign: String) -> SimUnit:
	if id_or_callsign == "":
		return null
	var w := _system.world
	var u := w.unit(id_or_callsign)
	return u if u else w.unit_by_callsign(id_or_callsign)


func _context_list(key: String) -> Array:
	var run := _system.current_run
	var a: Array = run.context.get(key, []) if run else _system.condition_context.get(key, [])
	return a


func _dialog(d: ScriptDialog, block: bool) -> void:
	_system.open_dialog(d)
	var run := _system.current_run
	if block and run:
		run.wait = ScriptRun.Wait.DIALOG
		run.wait_dialog = d

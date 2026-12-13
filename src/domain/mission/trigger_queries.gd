class_name TriggerQueries
extends RefCounted
## The questions trigger scripts ask about units and areas; [TriggerApi] adds the rest.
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

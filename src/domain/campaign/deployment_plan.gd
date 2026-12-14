class_name DeploymentPlan
extends RefCounted
## Unit selection before a mission: which recruit fills which slot within the points budget, and
## the resupply and replacements committed from the scenario's pools.
##
## Commits only ever add to a unit; resetting a unit gives back what it took from the pools.

## The scenario's deployment rules (slots, points, pools); not changed.
var deployment: Deployment
## Units the player may field, in pool order.
var recruits: Array[UnitData] = []
## Slot key -> template id of the unit in it.
var assignments: Dictionary[String, String] = {}
## Template id -> the unit's state, with commits applied.
var states: Dictionary[String, UnitState] = {}
## Equipment left to repair with, in percent points.
var equipment_pool := 0
## Rounds left per ammunition type.
var ammo_pools: Dictionary[Ammo.Type, int] = {}
## Personnel left to bring units up to strength.
var replacement_pool := 0

## Template id -> state before the first commit.
var _originals: Dictionary[String, UnitState] = {}


func _init(
	p_deployment: Deployment, p_recruits: Array[UnitData], p_states: Dictionary[String, UnitState]
) -> void:
	deployment = p_deployment
	recruits = p_recruits
	for t in recruits:
		var s: UnitState = p_states.get(t.id)
		states[t.id] = s.duplicate(true) if s else UnitState.fresh(t)
	equipment_pool = deployment.equipment_pool
	ammo_pools = deployment.ammo_pools.duplicate()
	replacement_pool = deployment.replacement_pool


## The recruit with [param id], or null.
func recruit(id: String) -> UnitData:
	for t in recruits:
		if t.id == id:
			return t
	return null


## The slot with [param key], or null.
func slot(key: String) -> UnitSlot:
	for s in deployment.slots:
		if s.key == key:
			return s
	return null


## The key of the slot [param id] is in, or "".
func slot_of(id: String) -> String:
	for key: String in assignments:
		if assignments[key] == id:
			return key
	return ""


## Points spent on the assigned units.
func points_used() -> int:
	var out := 0
	for id: String in assignments.values():
		out += recruit(id).cost
	return out


## Points still to spend.
func points_left() -> int:
	return deployment.unit_points - points_used()


## Every slot is filled.
func complete() -> bool:
	return assignments.size() == deployment.slots.size()


## Whether [param id] may go into [param key]: the slot is free (or already holds it), takes the
## unit's role, the points reach (a unit moved from another slot costs nothing more) and the
## unit has someone left to fight.
func can_assign(key: String, id: String) -> bool:
	var s := slot(key)
	var t := recruit(id)
	if s == null or t == null or not t.role in s.allowed_roles:
		return false
	if assignments.get(key, id) != id or states[id].strength <= 0.0:
		return false
	return slot_of(id) != "" or t.cost <= points_left()


## Put [param id] into [param key], moving it out of the slot it was in; false if not allowed.
func assign(key: String, id: String) -> bool:
	if not can_assign(key, id):
		return false
	assignments.erase(slot_of(id))
	assignments[key] = id
	return true


## Empty [param key].
func unassign(key: String) -> void:
	assignments.erase(key)


## Empty every slot.
func clear() -> void:
	assignments.clear()


## Logistics the assigned units bring, summed per kind (equipment, fuel, medical, repair).
func logistics() -> Dictionary[String, float]:
	var out: Dictionary[String, float] = {}
	for id: String in assignments.values():
		var t := recruit(id)
		for kind: String in t.throughput:
			out[kind] = out.get(kind, 0.0) + t.throughput[kind]
	return out


## Repair [param id] up to [param equipment_pct] and fill its ammunition up to [param ammo]
## (rounds per type), as far as the pools reach; nothing is taken away.
func resupply(id: String, equipment_pct: int, ammo: Dictionary[Ammo.Type, int]) -> void:
	var s := _edit(id)
	var pct := roundi(s.equipment * 100.0)
	var add := clampi(equipment_pct - pct, 0, equipment_pool)
	equipment_pool -= add
	s.equipment = minf(1.0, s.equipment + add / 100.0)
	var caps := recruit(id).ammo_caps
	for type: Ammo.Type in ammo:
		var have: int = s.ammo.get(type, 0)
		var cap: int = caps.get(type, 0)
		var pool: int = ammo_pools.get(type, 0)
		var rounds := clampi(mini(ammo[type], cap) - have, 0, pool)
		if rounds > 0:
			ammo_pools[type] -= rounds
			s.ammo[type] = have + rounds


## Bring [param id] up by [param personnel] from the replacement pool, at most to full
## strength; how many joined.
func reinforce(id: String, personnel: int) -> int:
	var s := _edit(id)
	var missing := maxi(0, recruit(id).strength - roundi(s.strength))
	var add := clampi(personnel, 0, mini(missing, replacement_pool))
	replacement_pool -= add
	s.strength += add
	return add


## Undo [param id]'s resupply and give it back to the pools.
func reset_supply(id: String) -> void:
	var o: UnitState = _originals.get(id)
	if o == null:
		return
	var s := states[id]
	equipment_pool += roundi((s.equipment - o.equipment) * 100.0)
	s.equipment = o.equipment
	for type: Ammo.Type in s.ammo:
		var taken: int = s.ammo[type] - o.ammo.get(type, 0)
		if taken > 0:
			ammo_pools[type] = ammo_pools.get(type, 0) + taken
	s.ammo = o.ammo.duplicate()


## Undo [param id]'s replacements and give them back to the pool.
func reset_replacements(id: String) -> void:
	var o: UnitState = _originals.get(id)
	if o == null:
		return
	replacement_pool += roundi(states[id].strength - o.strength)
	states[id].strength = o.strength
	if o.strength <= 0.0:
		assignments.erase(slot_of(id))


## States of the units whose supply or strength was changed here, by template id.
func changed_states() -> Dictionary[String, UnitState]:
	var out: Dictionary[String, UnitState] = {}
	for id: String in _originals:
		out[id] = states[id]
	return out


## States of the assigned units, by template id.
func deployed_states() -> Dictionary[String, UnitState]:
	var out: Dictionary[String, UnitState] = {}
	for id: String in assignments.values():
		out[id] = states[id]
	return out


func _edit(id: String) -> UnitState:
	if not _originals.has(id):
		_originals[id] = states[id].duplicate(true)
	return states[id]

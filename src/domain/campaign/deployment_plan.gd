class_name DeploymentPlan
extends RefCounted
## Unit selection before a mission: which recruit fills which slot within the points budget, and
## the resupply and replacements committed from the scenario's pools.
##
## Commits only ever add to a unit; resetting a unit gives back what it took from the pools.
## Repairs cost [constant REPAIR_COST] repair points a damaged vehicle and [constant REPLACE_COST]
## a destroyed one, which comes back with a full crew: the unit's spare men first, then the
## replacement pool.

## Repair points to make a damaged (immobilised or weapons out) vehicle work again.
const REPAIR_COST := 1
## Repair points to replace a destroyed vehicle.
const REPLACE_COST := 3

## The scenario's deployment rules (slots, points, pools); not changed.
var deployment: Deployment
## Units the player may field, in pool order.
var recruits: Array[UnitData] = []
## Slot key -> template id of the unit in it.
var assignments: Dictionary[String, String] = {}
## Template id -> the unit's state, with commits applied.
var states: Dictionary[String, UnitState] = {}
## Repair points left.
var repair_points := 0
## Rounds left per ammunition type.
var ammo_pools: Dictionary[Ammo.Type, int] = {}
## Personnel left to bring units up to strength.
var replacement_pool := 0

## Template id -> state before the first commit.
var _originals: Dictionary[String, UnitState] = {}
## Template id -> crew for replaced vehicles taken from the replacement pool / its spare men.
var _pool_crew: Dictionary[String, int] = {}
var _spare_crew: Dictionary[String, int] = {}


func _init(
	p_deployment: Deployment, p_recruits: Array[UnitData], p_states: Dictionary[String, UnitState]
) -> void:
	deployment = p_deployment
	recruits = p_recruits
	for t in recruits:
		var s: UnitState = p_states.get(t.id)
		states[t.id] = s.duplicate(true) if s else UnitState.fresh(t)
	repair_points = deployment.repair_points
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


## Fill [param id]'s ammunition up to [param ammo] (rounds per type), as far as the pools
## reach; nothing is taken away.
func resupply(id: String, ammo: Dictionary[Ammo.Type, int]) -> void:
	var s := _edit(id)
	var caps := recruit(id).ammo_caps
	for type: Ammo.Type in ammo:
		var have: int = s.ammo.get(type, 0)
		var cap: int = caps.get(type, 0)
		var pool: int = ammo_pools.get(type, 0)
		var rounds := clampi(mini(ammo[type], cap) - have, 0, pool)
		if rounds > 0:
			ammo_pools[type] -= rounds
			s.ammo[type] = have + rounds


## Repair [param id]'s damaged vehicles, as far as the repair points reach; how many.
func repair(id: String) -> int:
	var s := _edit(id)
	var done := 0
	for i in s.vehicles.size():
		var broken := s.vehicles[i] in [UnitState.IMMOBILISED, UnitState.WEAPONS_OUT]
		if broken and repair_points >= REPAIR_COST:
			s.vehicles[i] = UnitState.WORKING
			repair_points -= REPAIR_COST
			done += 1
	return done


## Replace [param id]'s destroyed vehicles, each with a full crew, as far as the repair points
## and the men (spare first, then the replacement pool) reach; how many.
func replace(id: String) -> int:
	var s := _edit(id)
	var types := _vehicle_types(recruit(id))
	var done := 0
	for i in mini(s.vehicles.size(), types.size()):
		if s.vehicles[i] != UnitState.DESTROYED or repair_points < REPLACE_COST:
			continue
		var crew := types[i].crew - s.crews[i]
		if crew > s.spare + replacement_pool:
			continue
		var from_spare := mini(crew, s.spare)
		s.spare -= from_spare
		_spare_crew[id] = _spare_crew.get(id, 0) + from_spare
		replacement_pool -= crew - from_spare
		_pool_crew[id] = _pool_crew.get(id, 0) + crew - from_spare
		s.strength += crew - from_spare
		s.crews[i] = types[i].crew
		s.vehicles[i] = UnitState.WORKING
		repair_points -= REPLACE_COST
		done += 1
	return done


## Bring [param id] up by [param personnel] from the replacement pool, at most to full
## strength; how many joined.
func reinforce(id: String, personnel: int) -> int:
	var s := _edit(id)
	var missing := maxi(0, recruit(id).strength - roundi(s.strength))
	var add := clampi(personnel, 0, mini(missing, replacement_pool))
	replacement_pool -= add
	s.strength += add
	if not s.vehicles.is_empty():
		s.spare += add  # they fill empty crews and teams when the unit goes into action
	return add


## Undo [param id]'s resupply, repairs and replaced vehicles, and give them back to the pools.
func reset_supply(id: String) -> void:
	var o: UnitState = _originals.get(id)
	if o == null:
		return
	var s := states[id]
	for i in mini(s.vehicles.size(), o.vehicles.size()):
		if s.vehicles[i] != o.vehicles[i]:
			repair_points += REPLACE_COST if o.vehicles[i] == UnitState.DESTROYED else REPAIR_COST
	s.vehicles = o.vehicles.duplicate()
	s.crews = o.crews.duplicate()
	var pool_crew: int = _pool_crew.get(id, 0)
	replacement_pool += pool_crew
	s.strength -= pool_crew
	s.spare += _spare_crew.get(id, 0)
	_pool_crew.erase(id)
	_spare_crew.erase(id)
	for type: Ammo.Type in s.ammo:
		var taken: int = s.ammo[type] - o.ammo.get(type, 0)
		if taken > 0:
			ammo_pools[type] = ammo_pools.get(type, 0) + taken
	s.ammo = o.ammo.duplicate()


## Undo [param id]'s replacements and give them back to the pool. Vehicles replaced with
## spare men are undone too, since those men may be the replacements.
func reset_replacements(id: String) -> void:
	var o: UnitState = _originals.get(id)
	if o == null:
		return
	if _spare_crew.has(id):
		reset_supply(id)
	var s := states[id]
	var pool_crew: int = _pool_crew.get(id, 0)
	var added := roundi(s.strength - o.strength) - pool_crew
	replacement_pool += added
	s.strength -= added
	if not s.vehicles.is_empty():
		s.spare -= added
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


# The template's vehicle types one per vehicle, in the order a unit's state lists them.
static func _vehicle_types(t: UnitData) -> Array[VehicleData]:
	var out: Array[VehicleData] = []
	for uv in t.vehicles:
		var v := t.vehicle_type(uv.vehicle_id)
		if v:
			for i in uv.count:
				out.append(v)
	return out


func _edit(id: String) -> UnitState:
	if not _originals.has(id):
		_originals[id] = states[id].duplicate(true)
	return states[id]

class_name SimOrders
extends RefCounted
## The commands units accept. The radio, scenario tasks and the AI all go through here, and each
## command says why it was refused so the unit can answer on the radio.

## Outcome of a command.
enum Result { OK, OUT_OF_ACTION, BROKEN, NO_PATH, NOT_ARTILLERY, NOT_ENGINEER, NO_AMMO }
## Kind of fire mission.
enum FireKind { HE, SMOKE, ILLUM }

## How far a retreat goes.
const RETREAT_M := 500.0
## Enemies this close count as threats to retreat from.
const THREAT_RANGE_M := 5000.0

# Weak: the world owns this object, and a strong link back would keep both alive forever.
var _world_ref: WeakRef
var _world: SimWorld:
	get:
		return _world_ref.get_ref() as SimWorld


func _init(world: SimWorld) -> void:
	_world_ref = weakref(world)


## Move to [param destination] along a [param route]; [param direct] goes in a straight line.
func move(
	u: SimUnit, destination: Vector2, route := PathGrid.Route.ROADS, direct: bool = false
) -> Result:
	var r := _check(u)
	if r != Result.OK:
		return r
	if u.mounting == SimUnit.Mounting.STAY_IN:
		u.mounting = SimUnit.Mounting.AUTO
	return (
		Result.OK if _world.movement.plan(_world, u, destination, route, direct) else Result.NO_PATH
	)


## Teams get out and stay on foot, moves included, until [method mount].
func dismount(u: SimUnit) -> Result:
	var r := _check(u)
	if r == Result.OK:
		Loadout.dismount(u)
		u.mounting = SimUnit.Mounting.STAY_OUT
	return r


## Teams get in where there is room and stay in until the next move order; from then on the
## unit decides again.
func mount(u: SimUnit) -> Result:
	var r := _check(u)
	if r == Result.OK:
		Loadout.mount(u)
		u.mounting = SimUnit.Mounting.STAY_IN
	return r


## Stop and stay put.
func hold(u: SimUnit) -> Result:
	var r := _check(u)
	if r == Result.OK:
		u.mover.stop()
		u.posture = SimUnit.Posture.NONE
	return r


## Attack: open fire and press on under fire, moving to [param destination] if given
## (route and [param direct] as for [method move]).
func attack(
	u: SimUnit, destination := Vector2.INF, route := PathGrid.Route.ROADS, direct := false
) -> Result:
	return _with_posture(u, SimUnit.Posture.ATTACK, destination, route, direct)


## Defend: dig in where it stands (or at [param destination]).
func defend(
	u: SimUnit, destination := Vector2.INF, route := PathGrid.Route.ROADS, direct := false
) -> Result:
	return _with_posture(u, SimUnit.Posture.DEFEND, destination, route, direct)


## Reconnoitre: see further and fire only when fired upon, moving to [param destination].
func recon(
	u: SimUnit, destination := Vector2.INF, route := PathGrid.Route.ROADS, direct := false
) -> Result:
	return _with_posture(u, SimUnit.Posture.RECON, destination, route, direct)


## Fall back [param distance_m] away from the enemies in reach, or to [param to_m] when given.
func retreat(u: SimUnit, distance_m: float = RETREAT_M, to_m := Vector2.INF) -> Result:
	var r := _check(u)
	if r != Result.OK:
		return r
	u.posture = SimUnit.Posture.NONE
	r = move(u, to_m if to_m.is_finite() else retreat_point(u, distance_m))
	u.mover.withdrawing = r == Result.OK
	return r


## Fire [param rounds] of [param kind] at [param target_m].
func fire(u: SimUnit, target_m: Vector2, kind: FireKind, rounds: int = 1) -> Result:
	var r := _check(u)
	if r != Result.OK:
		return r
	if not u.is_artillery():
		return Result.NOT_ARTILLERY
	var ammo := pick_indirect(u, kind)
	if ammo == Ammo.Type.NONE or not _world.artillery.request(_world, u, target_m, ammo, rounds):
		return Result.NO_AMMO
	return Result.OK


## Start an engineer task at [param target_m]; the unit moves there and works on arrival.
func engineer(u: SimUnit, kind: EngineerTask.Kind, target_m: Vector2) -> Result:
	var r := _check(u)
	if r != Result.OK:
		return r
	if not u.is_engineer():
		return Result.NOT_ENGINEER
	if not EngineerTask.has_stores(u, kind):
		return Result.NO_AMMO
	if kind == EngineerTask.Kind.CLEAR:
		target_m = EngineerSystem.clearing_site(_world, u, target_m)
	# Move first, so a refused move costs no engineer stores.
	r = move(u, target_m)
	if r == Result.OK:
		_world.engineers.request(_world, u, kind, target_m)
	return r


func set_combat_mode(u: SimUnit, mode: Stance.CombatMode) -> Result:
	var r := _check(u)
	if r == Result.OK:
		u.combat_mode = mode
	return r


func set_behaviour(u: SimUnit, b: Stance.Behaviour) -> Result:
	var r := _check(u)
	if r == Result.OK:
		u.behaviour = b
	return r


## The point [param distance_m] away from the enemies within [constant THREAT_RANGE_M],
## weighted towards the nearest; south when there are none (as before).
func retreat_point(u: SimUnit, distance_m: float) -> Vector2:
	var away := Vector2.ZERO
	for e in _world.enemies_of(u):
		var to_e := e.position_m - u.position_m
		var d := maxf(to_e.length(), 1.0)
		if d <= THREAT_RANGE_M:
			away -= to_e / d / (d * d)
	var dir := away.normalized() if away.length_squared() > 0.0 else Vector2.DOWN
	return (u.position_m + dir * distance_m).clamp(Vector2.ZERO, _world.terrain.size_m())


## The unit's indirect ammunition of [param kind], falling back to HE; NONE when it has neither.
static func pick_indirect(u: SimUnit, kind: FireKind) -> Ammo.Type:
	var wanted: Array[Ammo.Type] = []
	match kind:
		FireKind.SMOKE:
			wanted = [Ammo.Type.MORTAR_SMOKE, Ammo.Type.ARTILLERY_SMOKE]
		FireKind.ILLUM:
			wanted = [Ammo.Type.MORTAR_ILLUM, Ammo.Type.ARTILLERY_ILLUM]
	wanted.append_array([Ammo.Type.MORTAR_AP, Ammo.Type.ARTILLERY_AP])
	for t in wanted:
		if u.ammo.get(t, 0) > 0:
			return t
	return Ammo.Type.NONE


func _with_posture(
	u: SimUnit,
	p: SimUnit.Posture,
	destination: Vector2,
	route: PathGrid.Route,
	direct: bool,
) -> Result:
	var r := _check(u)
	if r != Result.OK:
		return r
	if destination.is_finite():
		r = move(u, destination, route, direct)
		if r != Result.OK:
			return r  # a refused move leaves the old posture and orders
	else:
		u.mover.stop()
	u.posture = p
	if p == SimUnit.Posture.ATTACK:
		u.combat_mode = Stance.CombatMode.OPEN_FIRE
	return Result.OK


func _check(u: SimUnit) -> Result:
	if not u.is_active():
		return Result.OUT_OF_ACTION
	if u.morale_state() == SimUnit.MoraleState.BROKEN:
		return Result.BROKEN
	return Result.OK

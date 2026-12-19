class_name OrderExecutor
extends RefCounted
## Carries out parsed radio orders in a [SimWorld]: finds the unit, works out where the
## order points (place, grid reference, another unit, or direction and distance) and
## calls [SimOrders].
##
## Only the player's own playable units take radio orders. Enemy units can be named as
## targets once some friendly unit sees them.

## Why an order was not carried out.
enum Failure {
	NONE,
	UNKNOWN_UNIT,
	OUT_OF_ACTION,
	BROKEN,
	NO_DESTINATION,
	NO_PATH,
	NO_TARGET,
	NOT_ARTILLERY,
	NOT_ENGINEER,
	NO_AMMO,
}

## Side whose units take orders.
var side: Stance.Side = Stance.Side.FRIEND

var _world: SimWorld


func _init(world: SimWorld, p_side := Stance.Side.FRIEND) -> void:
	_world = world
	side = p_side


## Carry out [param o]; [constant Failure.NONE] when the unit took it. REPORT and CUSTOM
## orders change nothing here (replies and triggers handle them).
func execute(o: RadioOrder) -> Failure:
	if o.kind == RadioOrder.Kind.CUSTOM:
		return Failure.NONE
	var u := unit_for(o.callsign)
	if u == null:
		return Failure.UNKNOWN_UNIT
	if not u.is_active():
		return Failure.OUT_OF_ACTION
	if o.kind == RadioOrder.Kind.REPORT:
		return Failure.NONE
	var dest := destination(u, o)
	if o.has_destination() and not dest.is_finite():
		return Failure.NO_TARGET if o.kind == RadioOrder.Kind.FIRE else Failure.NO_DESTINATION
	var route: PathGrid.Route = PathGrid.Route.ROADS if o.route < 0 else o.route as PathGrid.Route
	var orders := _world.orders
	var r: SimOrders.Result
	match o.kind:
		RadioOrder.Kind.MOVE:
			if not dest.is_finite():
				return Failure.NO_DESTINATION
			r = orders.move(u, dest, route, o.direct)
		RadioOrder.Kind.HOLD, RadioOrder.Kind.CANCEL:
			r = orders.hold(u)
		RadioOrder.Kind.ATTACK:
			r = orders.attack(u, dest, route, o.direct)
		RadioOrder.Kind.DEFEND:
			r = orders.defend(u, dest, route, o.direct)
		RadioOrder.Kind.RECON:
			r = orders.recon(u, dest, route, o.direct)
		RadioOrder.Kind.RETREAT:
			var dist := o.distance_m() if o.distance > 0.0 else SimOrders.RETREAT_M
			r = orders.retreat(u, dist, dest)
		RadioOrder.Kind.FIRE:
			if not dest.is_finite():
				return Failure.NO_TARGET
			r = orders.fire(u, dest, o.fire_kind, o.rounds)
		RadioOrder.Kind.ENGINEER:
			r = orders.engineer(u, o.engineer_task, dest if dest.is_finite() else u.position_m)
		RadioOrder.Kind.HOLD_FIRE:
			r = orders.set_combat_mode(u, Stance.CombatMode.FORCED_HOLD_FIRE)
		RadioOrder.Kind.OPEN_FIRE:
			r = orders.set_combat_mode(u, Stance.CombatMode.OPEN_FIRE)
		RadioOrder.Kind.RETURN_FIRE:
			r = orders.set_combat_mode(u, Stance.CombatMode.DO_NOT_FIRE_UNLESS_FIRED_UPON)
		RadioOrder.Kind.DISMOUNT:
			r = orders.dismount(u)
		RadioOrder.Kind.MOUNT:
			r = orders.mount(u)
	return _failure(r)


## The unit [param callsign] names if it takes orders from this side, else null.
func unit_for(callsign: String) -> SimUnit:
	var u := _world.unit_by_callsign(callsign)
	return u if u != null and u.playable and u.side == side else null


## Callsigns of every unit that takes orders from this side, in the mission now.
func callsigns() -> PackedStringArray:
	var out := PackedStringArray()
	for u in _world.units:
		if u.playable and u.side == side:
			out.append(u.callsign)
	return out


## Where [param o] points for [param u], or INF when it names nowhere (or nowhere known):
## a place, then a grid reference, then a unit, then a direction and distance.
func destination(u: SimUnit, o: RadioOrder) -> Vector2:
	if o.place_m.is_finite():
		return o.place_m
	if not o.grid.is_empty():
		var p := MapGrid.to_position(o.grid, _world.terrain_data)
		var inside := Rect2(Vector2.ZERO, _world.terrain.size_m()).has_point(p)
		return p if p.is_finite() and inside else Vector2.INF
	if not o.target_callsign.is_empty():
		var t := _world.unit_by_callsign(o.target_callsign)
		if t == null or not t.is_active() or not (t.side == side or is_known(t)):
			return Vector2.INF
		return t.position_m
	if o.direction != Vector2.ZERO and o.distance > 0.0:
		return u.position_m + o.direction * o.distance_m()
	return Vector2.INF


## Some unit of this side can see [param enemy].
func is_known(enemy: SimUnit) -> bool:
	for obs in _world.active_on(side):
		if _world.spotting.sees(obs, enemy):
			return true
	return false


static func _failure(r: SimOrders.Result) -> Failure:
	match r:
		SimOrders.Result.OUT_OF_ACTION:
			return Failure.OUT_OF_ACTION
		SimOrders.Result.BROKEN:
			return Failure.BROKEN
		SimOrders.Result.NO_PATH:
			return Failure.NO_PATH
		SimOrders.Result.NOT_ARTILLERY:
			return Failure.NOT_ARTILLERY
		SimOrders.Result.NOT_ENGINEER:
			return Failure.NOT_ENGINEER
		SimOrders.Result.NO_AMMO:
			return Failure.NO_AMMO
	return Failure.NONE

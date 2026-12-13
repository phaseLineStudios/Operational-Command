class_name TaskRunner
extends RefCounted
## Runs one unit's chain of scenario tasks in order. A task held by a trigger does not start
## until [method release] lets it go. A patrol loops while it is the last task or the next
## one is held; otherwise it walks one lap.

## How close counts as there.
const ARRIVE_M := 30.0
## Seconds between tries to restart a move that was stopped or turned aside.
const RETRY_S := 10.0

var unit: SimUnit
## The chain, in order.
var tasks: Array[ScenarioTask] = []
## Position in [member tasks] of the running task; tasks.size() when done.
var current: int = 0

var _held: Dictionary[ScenarioTask, bool] = {}
var _started := false
var _until_s := 0.0
var _retry_s := 0.0
var _goal := Vector2.INF
var _points := PackedVector2Array()
var _point := 0


func _init(p_unit: SimUnit, chain: Array[ScenarioTask]) -> void:
	unit = p_unit
	tasks = chain


## True once every task has finished.
func is_done() -> bool:
	return current >= tasks.size()


## Drop the tasks not yet finished.
func cancel() -> void:
	current = tasks.size()


## Hold [param task] until [method release].
func hold(task: ScenarioTask) -> void:
	_held[task] = true


func release(task: ScenarioTask) -> void:
	_held.erase(task)


func tick(world: SimWorld) -> void:
	if is_done() or not unit.is_active():
		return
	var task := tasks[current]
	if not _started:
		if _held.has(task):
			return
		_started = true
		if not _begin(world, task):
			_next()
		return
	if _update(world, task):
		_next()


func _next() -> void:
	current += 1
	_started = false


## Start [param task]; false if it finished at once or cannot run.
func _begin(world: SimWorld, task: ScenarioTask) -> bool:
	var orders := world.orders
	if task is SetBehaviourTask:
		orders.set_behaviour(unit, (task as SetBehaviourTask).behaviour)
		return false
	if task is SetCombatModeTask:
		orders.set_combat_mode(unit, (task as SetCombatModeTask).combat_mode)
		return false
	if task is WaitTask:
		_until_s = world.time_s + (task as WaitTask).duration_s
		return true
	if task is PatrolTask:
		var r := (task as PatrolTask).radius_m
		var c := task.position_m
		_points = PackedVector2Array(
			[c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]
		)
		_point = 0
		_until_s = -1.0
		return _go(world, _points[0])
	if task is MoveTask or task is DefendTask:
		_until_s = -1.0
		return _go(world, task.position_m)
	return false


## Advance [param task]; true when it is finished.
func _update(world: SimWorld, task: ScenarioTask) -> bool:
	if task is WaitTask:
		return world.time_s >= _until_s
	if _until_s >= 0.0:  # dwelling at a point or holding after a defend
		if world.time_s < _until_s:
			return false
		_until_s = -1.0
		if task is DefendTask:
			return true
		return _next_point(world, task)
	if not _arrived():
		_keep_going(world)
		return false
	if task is PatrolTask:
		_until_s = world.time_s + (task as PatrolTask).dwell_s
		return false
	if task is DefendTask and (task as DefendTask).hold_time_s > 0.0:
		_until_s = world.time_s + (task as DefendTask).hold_time_s
		return false
	return true


func _next_point(world: SimWorld, _task: ScenarioTask) -> bool:
	_point += 1
	if _point >= _points.size():
		if not _loops():
			return true
		_point = 0
	_go(world, _points[_point])
	return false


func _loops() -> bool:
	return current + 1 >= tasks.size() or _held.has(tasks[current + 1])


## Order a move to [param goal]; false if no path exists.
func _go(world: SimWorld, goal: Vector2) -> bool:
	_goal = goal
	_retry_s = world.time_s + RETRY_S
	var r := (
		world.orders.defend(unit, goal)
		if tasks[current] is DefendTask
		else world.orders.move(unit, goal)
	)
	return r == SimOrders.Result.OK or r == SimOrders.Result.BROKEN


func _arrived() -> bool:
	return (
		unit.position_m.distance_to(_goal) <= ARRIVE_M
		or (
			unit.mover.state == UnitMover.State.ARRIVED
			and unit.mover.destination_m.distance_to(_goal) <= ARRIVE_M * 4.0
		)
	)


## Restart the move if something stopped or turned the unit aside (it broke and fell back,
## got stuck), once it can move again. A player's unit is left alone: the turn may be an order.
func _keep_going(world: SimWorld) -> void:
	if unit.playable:
		return
	var on_way := (
		unit.mover.state in [UnitMover.State.MOVING, UnitMover.State.PAUSED]
		and unit.mover.destination_m.distance_to(_goal) <= ARRIVE_M
	)
	if on_way or world.time_s < _retry_s:
		return
	if unit.morale_state() != SimUnit.MoraleState.BROKEN:
		_go(world, _goal)
	_retry_s = world.time_s + RETRY_S

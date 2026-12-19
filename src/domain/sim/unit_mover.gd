class_name UnitMover
extends RefCounted
## Where one unit is going and how far along its path it is.

## Movement state, as reported to the map and the radio.
enum State { IDLE, MOVING, PAUSED, BLOCKED, ARRIVED }

var state: State = State.IDLE
## Final goal, or [constant Vector2.INF] when there is none.
var destination_m: Vector2 = Vector2.INF
## Points to visit, in metres; the unit is heading for [member index].
var path := PackedVector2Array()
var index: int = 0
## How the path was chosen (re-plans keep it).
var route := PathGrid.Route.ROADS
## Straight line, ignoring the path grid.
var direct: bool = false
## Estimated seconds to the destination at the last tick.
var eta_s: float = 0.0
## Falling back: the move goes on under fire.
var withdrawing := false


## Follow [param p_path] to [param destination].
func start(
	p_path: PackedVector2Array, destination: Vector2, p_route: PathGrid.Route, p_direct: bool
) -> void:
	path = p_path
	index = 0
	destination_m = destination
	route = p_route
	direct = p_direct
	withdrawing = false
	state = State.MOVING


## Forget the path and stand still.
func stop() -> void:
	path = PackedVector2Array()
	index = 0
	destination_m = Vector2.INF
	eta_s = 0.0
	state = State.IDLE


func pause() -> void:
	if state == State.MOVING:
		state = State.PAUSED


func resume() -> void:
	if state == State.PAUSED:
		state = State.MOVING


## Has somewhere to go (moving, paused or blocked on the way).
func has_destination() -> bool:
	return destination_m.is_finite() and state != State.ARRIVED and state != State.IDLE


## Move from [param pos] up to [param distance_m] along the path; returns the new position and
## switches to ARRIVED after the last point.
func advance(pos: Vector2, distance_m: float) -> Vector2:
	var remain := distance_m
	while remain > 0.0 and index < path.size():
		var target := path[index]
		var d := pos.distance_to(target)
		if d <= remain:
			remain -= d
			pos = target
			index += 1
		else:
			pos += (target - pos) / d * remain
			remain = 0.0
	if index >= path.size():
		state = State.ARRIVED
	return pos


## [param pos] followed by the points still to visit.
func remaining(pos: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array([pos])
	out.append_array(path.slice(index))
	return out

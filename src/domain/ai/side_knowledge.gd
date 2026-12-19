class_name SideKnowledge
extends RefCounted
## What one side knows of its enemies: who it sees now, and where it last saw or heard the
## others (heard: only to the nearest [constant HEARD_GRID_M]). The commander plans from this
## only, never from the true positions.

## Seconds a contact is remembered after it was last seen.
const MEMORY_S := 180.0
## Grid a heard enemy's position is known to, metres.
const HEARD_GRID_M := 250.0

var side: Stance.Side

var _seen_s: Dictionary[SimUnit, float] = {}
var _seen_at: Dictionary[SimUnit, Vector2] = {}
var _visible: Dictionary[SimUnit, bool] = {}


func _init(p_side: Stance.Side) -> void:
	side = p_side


## Record what the side's units see now; forget old and destroyed contacts.
func update(world: SimWorld) -> void:
	_visible.clear()
	for u in world.active_on(side):
		for t in world.spotting.targets_of(u):
			_visible[t] = true
			_seen_s[t] = world.time_s
			_seen_at[t] = t.position_m
	for u in world.active_on(side):
		for t in world.spotting.heard_by(u):
			if not _visible.has(t):
				_seen_s[t] = world.time_s
				_seen_at[t] = rough(t.position_m)
	for t: SimUnit in _seen_s.keys():
		if not t.is_active() or world.time_s - _seen_s[t] > MEMORY_S:
			_seen_s.erase(t)
			_seen_at.erase(t)


## [param p] as hearing gives it: the middle of its [constant HEARD_GRID_M] square.
static func rough(p: Vector2) -> Vector2:
	return ((p / HEARD_GRID_M).floor() + Vector2(0.5, 0.5)) * HEARD_GRID_M


## True if some unit of the side sees [param t] now.
func sees(t: SimUnit) -> bool:
	return _visible.has(t)


## Enemies seen now.
func visible() -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	out.assign(_visible.keys())
	return out


## Enemies remembered, seen now or within [constant MEMORY_S].
func known() -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	out.assign(_seen_s.keys())
	return out


## Where [param t] was last seen.
func last_position(t: SimUnit) -> Vector2:
	return _seen_at.get(t, Vector2.INF)


## Seconds since [param t] was last seen; INF if never.
func age_s(t: SimUnit, now_s: float) -> float:
	return now_s - _seen_s[t] if _seen_s.has(t) else INF


## Where the known enemy closest to [param p] was last seen; INF if none is known.
func nearest(p: Vector2) -> Vector2:
	var best := Vector2.INF
	for t in _seen_at:
		if _seen_at[t].distance_to(p) < best.distance_to(p):
			best = _seen_at[t]
	return best

class_name SpottingSystem
extends SimSystem
## Who sees whom. Each unit has its own contact list of enemies it can see; sight is not
## symmetric (a stealthy unit in woods sees a careless one in the open first). It also hears
## enemy vehicles driving that it cannot see ([Sights.heard_m]): it knows roughly where they are
## but cannot shoot at them.
##
## Pairs where someone moved are re-checked about once a second, every pair every
## [constant FULL_CHECK_S] (light, smoke and weather change slowly).

## Seconds between checks of every pair.
const FULL_CHECK_S := 5.0
## Ticks between checks of pairs where someone moved; units are spread over these ticks.
const MOVED_CHECK_TICKS := 5

var _seen: Dictionary[SimUnit, Dictionary] = {}
var _heard: Dictionary[SimUnit, Dictionary] = {}
var _full_due := true


func tick(world: SimWorld, _dt: float) -> void:
	var full_ticks := roundi(FULL_CHECK_S / SimWorld.TICK_S)
	var refresh := _full_due
	_full_due = false
	for i in world.units.size():
		var obs := world.units[i]
		if not _seen.has(obs):
			_seen[obs] = {}
			_heard[obs] = {}
		var seen: Dictionary = _seen[obs]
		var heard: Dictionary = _heard[obs]
		for t: SimUnit in seen.keys():
			if not obs.is_active() or not t.is_alive():
				_lose(world, obs, t)
		if not obs.is_active():
			heard.clear()
			continue
		# Each observer gets its full check on its own tick, so the work is spread out.
		var full := refresh or (world.ticks + i) % full_ticks == 0
		var my_turn := (world.ticks + i) % MOVED_CHECK_TICKS == 0
		for t in world.units:
			if t.side == obs.side:
				continue
			if not t.is_alive():
				heard.erase(t)
				continue
			if full or (my_turn and _moved_recently(obs, t)):
				var now := world.los.can_see(obs, t)
				if now and not seen.has(t):
					seen[t] = true
					world.events.contact_gained.emit(obs, t)
				elif not now and seen.has(t):
					_lose(world, obs, t)
				_listen(world, obs, t, not now, heard)


## Check every pair on the next tick (smoke landed, the map changed).
## shortcut: all pairs in one tick (~0.2 s at 40 units in contact); fine for the odd smoke
## round, spread it out like the periodic check if smoke missions get frequent.
func refresh_all() -> void:
	_full_due = true


## [param observer] can currently see [param target].
func sees(observer: SimUnit, target: SimUnit) -> bool:
	return _seen.has(observer) and _seen[observer].has(target)


## Enemies [param observer] hears driving but does not see.
func heard_by(observer: SimUnit) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	if _heard.has(observer):
		out.assign(_heard[observer].keys())
	return out


## Enemies [param observer] can currently see.
func targets_of(observer: SimUnit) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	if _seen.has(observer):
		out.assign(_seen[observer].keys())
	return out


## Drop every contact with [param u] and its own, as it leaves the mission.
func forget(world: SimWorld, u: SimUnit) -> void:
	for obs: SimUnit in _seen.keys():
		if _seen[obs].has(u):
			_lose(world, obs, u)
		_heard[obs].erase(u)
	if _seen.has(u):
		for t: SimUnit in _seen[u].keys():
			_lose(world, u, t)
	_seen.erase(u)
	_heard.erase(u)


## Some enemy unit can see [param target] (whether its side knows where it is).
func is_spotted(target: SimUnit) -> bool:
	for obs: SimUnit in _seen:
		if _seen[obs].has(target):
			return true
	return false


# Hearing of [param t] by [param obs] when it does not see it ([param unseen]).
static func _listen(
	world: SimWorld, obs: SimUnit, t: SimUnit, unseen: bool, heard: Dictionary
) -> void:
	var range_m := obs.position_m.distance_to(t.position_m)
	var now := unseen and t.is_active() and range_m <= Sights.heard_m(obs, t, world.weather.rain)
	if now and not heard.has(t):
		heard[t] = true
		world.events.contact_heard.emit(obs, t)
	elif not now:
		heard.erase(t)


func _lose(world: SimWorld, obs: SimUnit, t: SimUnit) -> void:
	_seen[obs].erase(t)
	world.events.contact_lost.emit(obs, t)


# Movement since the last moved-check: approximated by "moving now", which covers every tick of a
# move including drift.
static func _moved_recently(a: SimUnit, b: SimUnit) -> bool:
	return a.is_moving() or b.is_moving() or a.hazard == SimUnit.Hazard.LOST

class_name SpottingSystem
extends SimSystem
## Who sees whom. Each unit has its own contact list of enemies it can see; sight is not
## symmetric (a stealthy unit in woods sees a careless one in the open first).
##
## Pairs where someone moved are re-checked about once a second, every pair every
## [constant FULL_CHECK_S] (light, smoke and weather change slowly).

## Seconds between checks of every pair.
const FULL_CHECK_S := 5.0
## Ticks between checks of pairs where someone moved; units are spread over these ticks.
const MOVED_CHECK_TICKS := 5

var _seen: Dictionary[SimUnit, Dictionary] = {}
var _full_due := true


func tick(world: SimWorld, _dt: float) -> void:
	var full_ticks := roundi(FULL_CHECK_S / SimWorld.TICK_S)
	var refresh := _full_due
	_full_due = false
	for i in world.units.size():
		var obs := world.units[i]
		if not _seen.has(obs):
			_seen[obs] = {}
		var seen: Dictionary = _seen[obs]
		for t: SimUnit in seen.keys():
			if not obs.is_active() or not t.is_alive():
				_lose(world, obs, t)
		if not obs.is_active():
			continue
		# Each observer gets its full check on its own tick, so the work is spread out.
		var full := refresh or (world.ticks + i) % full_ticks == 0
		var my_turn := (world.ticks + i) % MOVED_CHECK_TICKS == 0
		for t in world.units:
			if t.side == obs.side or not t.is_alive():
				continue
			if full or (my_turn and _moved_recently(obs, t)):
				var now := world.los.can_see(obs, t)
				if now and not seen.has(t):
					seen[t] = true
					world.events.contact_gained.emit(obs, t)
				elif not now and seen.has(t):
					_lose(world, obs, t)


## Check every pair on the next tick (smoke landed, the map changed).
## shortcut: all pairs in one tick (~0.2 s at 40 units in contact); fine for the odd smoke
## round, spread it out like the periodic check if smoke missions get frequent.
func refresh_all() -> void:
	_full_due = true


## [param observer] can currently see [param target].
func sees(observer: SimUnit, target: SimUnit) -> bool:
	return _seen.has(observer) and _seen[observer].has(target)


## Enemies [param observer] can currently see.
func targets_of(observer: SimUnit) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	if _seen.has(observer):
		out.assign(_seen[observer].keys())
	return out


## Some enemy unit can see [param target] (whether its side knows where it is).
func is_spotted(target: SimUnit) -> bool:
	for obs: SimUnit in _seen:
		if _seen[obs].has(target):
			return true
	return false


func _lose(world: SimWorld, obs: SimUnit, t: SimUnit) -> void:
	_seen[obs].erase(t)
	world.events.contact_lost.emit(obs, t)


# Movement since the last moved-check: approximated by "moving now", which covers every tick of a
# move including drift.
static func _moved_recently(a: SimUnit, b: SimUnit) -> bool:
	return a.is_moving() or b.is_moving() or a.hazard == SimUnit.Hazard.LOST

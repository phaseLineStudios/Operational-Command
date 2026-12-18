class_name MissionObjectives
extends RefCounted
## The state of each briefing objective during a mission.

## An objective's state set to [param state].
signal changed(id: String, state: State)

## Written as 0, 1, 2 by old scripts.
enum State { PENDING, SUCCESS, FAILED }
## How the mission went, judged on the objectives.
enum Outcome { UNDECIDED, SUCCESS, PARTIAL, FAILED }

var _states: Dictionary[String, State] = {}
var _titles: Dictionary[String, String] = {}


func _init(objectives: Array[Objective]) -> void:
	for o in objectives:
		_states[o.id] = State.PENDING
		_titles[o.id] = o.title


## Every objective id, in briefing order.
func ids() -> Array[String]:
	return _states.keys()


## The objective's text in the briefing; "" for an unknown id.
func title(id: String) -> String:
	return _titles.get(id, "")


func has(id: String) -> bool:
	return _states.has(id)


## PENDING for an unknown id.
func state(id: String) -> State:
	return _states.get(id, State.PENDING)


## Set [param id] to [param s]. Unknown ids are logged and ignored.
func set_state(id: String, s: State) -> void:
	if not _states.has(id):
		Log.warn("mission", "no objective '%s'" % id)
		return
	if _states[id] == s:
		return
	_states[id] = s
	changed.emit(id, s)


## True when there are objectives and none is pending.
func all_decided() -> bool:
	return not _states.is_empty() and not _states.values().has(State.PENDING)


func outcome() -> Outcome:
	var won := 0
	var lost := 0
	for s: State in _states.values():
		won += int(s == State.SUCCESS)
		lost += int(s == State.FAILED)
	if _states.is_empty() or won + lost < _states.size():
		return Outcome.UNDECIDED
	if lost == 0:
		return Outcome.SUCCESS
	return Outcome.FAILED if won == 0 else Outcome.PARTIAL

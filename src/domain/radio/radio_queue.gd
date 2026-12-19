class_name RadioQueue
extends RefCounted
## Messages waiting to go out on the net: the most urgent first, oldest first among equals,
## with a pause between any two transmissions and a longer one between two from the same
## unit. When full, the least urgent message is dropped. A unit's [code]IMMEDIATE[/code] call
## that goes out ahead of older routine or deferred traffic says "break, break, break" first;
## artillery ([code]FLASH[/code]) goes ahead without it.

## Most messages waiting at once.
const MAX_WAITING := 10
## Seconds between any two transmissions.
const GAP_S := 1.0
## Seconds between two transmissions of one unit.
const UNIT_GAP_S := 3.0

var _waiting: Array[RadioMessage] = []
var _last_s := -INF
var _serial := 0
var _unit_last_s: Dictionary[SimUnit, float] = {}


## Queue [param m]; returns false if it was dropped for something more urgent.
func push(m: RadioMessage) -> bool:
	_serial += 1
	m.serial = _serial
	_waiting.append(m)
	_waiting.sort_custom(_before)
	if _waiting.size() > MAX_WAITING:
		var dropped: RadioMessage = _waiting.pop_back()
		return dropped != m
	return true


## The next message that may go out at [param now_s], or null. Waits on the overall gap;
## a unit still inside its own gap is skipped for the next one in line. Messages of units
## knocked out while waiting are thrown away.
func pop(now_s: float) -> RadioMessage:
	if now_s - _last_s < GAP_S:
		return null
	_waiting = _waiting.filter(
		func(m: RadioMessage) -> bool: return m.unit == null or m.unit.is_active()
	)
	for i in _waiting.size():
		var m := _waiting[i]
		if m.unit == null or now_s - _unit_last_s.get(m.unit, -INF) >= UNIT_GAP_S:
			_waiting.remove_at(i)
			m.breaking = _cuts_in(m)
			_last_s = now_s
			if m.unit:
				_unit_last_s[m.unit] = now_s
			return m
	return null


## Number of messages waiting.
func size() -> int:
	return _waiting.size()


## Forget every waiting message.
func clear() -> void:
	_waiting.clear()


# [param m] is a unit's IMMEDIATE call going out ahead of older ROUTINE or DEFERRED traffic.
func _cuts_in(m: RadioMessage) -> bool:
	if m.unit == null or m.plain or m.priority != VoiceLine.Priority.IMMEDIATE:
		return false
	return _waiting.any(
		func(w: RadioMessage) -> bool:
			return w.serial < m.serial and w.priority <= VoiceLine.Priority.ROUTINE
	)


static func _before(a: RadioMessage, b: RadioMessage) -> bool:
	if a.priority != b.priority:
		return a.priority > b.priority
	return a.serial < b.serial

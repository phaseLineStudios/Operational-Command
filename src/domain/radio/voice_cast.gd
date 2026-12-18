class_name VoiceCast
extends RefCounted
## Who speaks in which voice on one mission's net. Every unit and station gets a voice no one
## else has, until all are taken; then voices are used again in turn. A unit's own voice (set
## in the editor) is kept. HQ always speaks in [constant RadioVoices.HQ].

var _pool: Array[String] = []
var _of: Dictionary[String, String] = {}
var _reused := 0


## Give [param units] their voices now, in list order, so a mission sounds the same each time.
func _init(units: Array[SimUnit], voices: Array[String] = RadioVoices.ids()) -> void:
	_pool = voices.filter(func(v: String) -> bool: return v != RadioVoices.HQ)
	for u in units:
		if u.voice != "":
			_of[u.id] = u.voice
	for u in units:
		if not _of.has(u.id):
			_of[u.id] = _take()


## The voice of [param unit], or of [param station] without a unit (empty station is HQ).
func voice_for(unit: SimUnit, station := "") -> String:
	if unit == null and station == "":
		return RadioVoices.HQ
	var key := unit.id if unit else "station:" + station
	if not _of.has(key):
		_of[key] = unit.voice if unit and unit.voice != "" else _take()
	return _of[key]


func _take() -> String:
	if _pool.is_empty():
		return RadioVoices.HQ
	var used := _of.values()
	for v in _pool:
		if not v in used:
			return v
	_reused += 1
	return _pool[(_reused - 1) % _pool.size()]

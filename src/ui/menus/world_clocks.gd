class_name WorldClocks
extends GridContainer
## Clocks for the capitals that matter, from the computer's UTC time.

## Name and hours from UTC.
# shortcut: winter offsets, no daylight saving (the campaigns are set in autumn); use the tz
# database if a mission ever needs summer time.
const ZONES: Array[Array] = [["ZULU", 0.0], ["BONN", 1.0], ["WASHINGTON", -5.0], ["MOSCOW", 3.0]]

var _times: Array[Label] = []


func _ready() -> void:
	columns = 2
	add_theme_constant_override(&"h_separation", 24)
	for zone in ZONES:
		var name_label := Label.new()
		name_label.theme_type_variation = &"DimLabel"
		name_label.text = str(zone[0])
		add_child(name_label)
		var time := Label.new()
		add_child(time)
		_times.append(time)
	_tick()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.timeout.connect(_tick)
	add_child(timer)
	timer.start()


## "HH:MM:SS" at [param unix] seconds, [param offset_hours] from UTC.
static func clock_text(unix: float, offset_hours: float) -> String:
	var s := posmod(int(unix + offset_hours * 3600.0), 86400)
	return "%02d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60]


func _tick() -> void:
	var now := Time.get_unix_time_from_system()
	for i in _times.size():
		var offset: float = ZONES[i][1]
		_times[i].text = clock_text(now, offset)

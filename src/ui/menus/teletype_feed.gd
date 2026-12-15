class_name TeletypeFeed
extends VBoxContainer
## A message log that types out a new intercept every few seconds; the oldest scroll off.

## Messages, picked in a shuffled order so none repeats before all have been shown.
const MESSAGES: Array[String] = [
	"SIGINT // 8 GDA RADIO TRAFFIC UP 40% NEAR EISENACH",
	"IMINT // BRIDGING EQUIPMENT SIGHTED AT GOTHA RAILHEAD",
	"BRIXMIS // TOUR 14 REPORTS T-72 COLUMN ON F7 WESTBOUND",
	"11 ACR // OP ALPHA REPORTS QUIET ON THE BORDER",
	"NORTHAG // EXERCISE ABLE ARCHER 83 PHASE 2 BEGINS",
	"AWACS // NO AIR ACTIVITY OVER THE BALTIC",
	"WEATHER // FOG IN THE FULDA GAP, CLEARING BY 1100Z",
	"CENTAG // REFORGER UNITS ARRIVING BREMERHAVEN",
	"SIGINT // GSFG HQ WUENSDORF ON COMMAND NET",
	"BND // RESERVISTS CALLED UP IN BEZIRK MAGDEBURG",
	"LOGISTICS // POL STOCKS AT 82 PERCENT",
	"MLM // SOVIET LIAISON TOUR DETAINED NEAR KASSEL",
	"BORDER // BGS PATROL REPORTS NEW FENCE WORK AT HOF",
	"NAVY // BALTIC FLEET UNITS LEAVE BALTIYSK",
	"COMMS // HOTLINE TEST WASHINGTON-MOSCOW NOMINAL",
	"SIGINT // 1 GTA MOVES FORWARD COMMAND POST",
	"RECCE // RF-4C PASS ALONG THE INNER GERMAN BORDER COMPLETE",
	"CIVIL // AUTOBAHN A4 CLOSED AT HERLESHAUSEN",
	"ARTY // FIRE SUPPORT NETS TESTED, ALL STATIONS ANSWER",
	"INTEL // NO CHANGE IN WARSAW PACT READINESS",
]

## Seconds between messages.
@export var interval := 4.5
## Lines kept on screen.
@export var max_lines := 6
## Letters per second as a message types out.
@export var chars_per_s := 45.0

var _order: Array[int] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i in 3:
		add_line(_next_message(), false)
	var timer := Timer.new()
	timer.wait_time = interval
	timer.timeout.connect(func() -> void: add_line(_next_message()))
	add_child(timer)
	timer.start()


## Add [param message] stamped with the UTC time, typed out when [param animate]; drops the
## oldest lines past [member max_lines].
func add_line(message: String, animate := true) -> Label:
	for old in _lines():
		old.theme_type_variation = &"DimLabel"
	var line := Label.new()
	line.text = (
		"%sZ  %s" % [Time.get_time_string_from_system(true).substr(0, 5).replace(":", ""), message]
	)
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.clip_text = true
	add_child(line)
	if animate:
		TypeOut.play(line, chars_per_s)
	var lines := _lines()
	for i in maxi(lines.size() - max_lines, 0):
		remove_child(lines[i])
		lines[i].queue_free()
	return line


func _lines() -> Array[Label]:
	var out: Array[Label] = []
	for c in get_children():
		if c is Label:
			out.append(c as Label)
	return out


func _next_message() -> String:
	if _order.is_empty():
		_order.assign(range(MESSAGES.size()))
		for i in range(_order.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var t := _order[i]
			_order[i] = _order[j]
			_order[j] = t
	return MESSAGES[_order.pop_back()]

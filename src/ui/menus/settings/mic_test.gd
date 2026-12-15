class_name MicTest
extends VBoxContainer
## The microphone test on the settings screen: a level meter (with the noise gate marked) and a
## button to hold while speaking an order, showing what speech recognition heard.

## Lowest level the meter shows, in dB.
const FLOOR_DB := -60.0

## The noise gate to mark, 0–100 (the slider's value, before it is applied).
var gate_pct := 0.0

var _meter := Control.new()
var _button := Button.new()
var _heard := Label.new()
var _level := 0.0
var _ok := false


func _ready() -> void:
	add_theme_constant_override(&"separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	add_child(row)
	_meter.custom_minimum_size = Vector2(0, 18)
	_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meter.draw.connect(_draw_meter)
	row.add_child(_meter)
	_button.text = "HOLD TO TEST"
	_button.button_down.connect(_start)
	_button.button_up.connect(_stop)
	row.add_child(_button)
	_heard.theme_type_variation = &"DimLabel"
	_heard.text = "HEARD: -"
	_heard.clip_text = true
	add_child(_heard)
	_ok = SpeechToText.monitor(true)
	if not _ok:
		_heard.text = "NO MICROPHONE INPUT"
	SpeechToText.partial.connect(_show)
	SpeechToText.result.connect(_show)


func _exit_tree() -> void:
	_stop()
	SpeechToText.monitor(false)


func _process(_delta: float) -> void:
	_level = SpeechToText.input_level()
	_meter.queue_redraw()


## Where [param amplitude] (0–1) sits on the meter, 0–1 (decibels, from [constant FLOOR_DB]).
static func meter_at(amplitude: float) -> float:
	if amplitude <= 0.0:
		return 0.0
	return clampf(1.0 - linear_to_db(amplitude) / FLOOR_DB, 0.0, 1.0)


func _draw_meter() -> void:
	var r := Rect2(Vector2.ZERO, _meter.size)
	var ink := get_theme_color(&"font_color", &"Label")
	_meter.draw_rect(r, Color(ink, 0.08))
	var gate := SpeechToTextService.gate_level(gate_pct)
	var lit := Color(ink, 0.85) if _level >= gate else Color(ink, 0.35)
	_meter.draw_rect(Rect2(r.position, Vector2(r.size.x * meter_at(_level), r.size.y)), lit)
	if gate > 0.0:
		var x := r.size.x * meter_at(gate)
		_meter.draw_line(Vector2(x, -2), Vector2(x, r.size.y + 2), Color(1.0, 0.72, 0.3), 2.0)
	_meter.draw_rect(r, Color(ink, 0.5), false, 1.0)


func _start() -> void:
	if not SpeechToText.is_available():
		_heard.text = "SPEECH RECOGNITION IS NOT AVAILABLE ON THIS SYSTEM"
		return
	if not SpeechToText.is_listening():
		if not SpeechToText.has_vocabulary():  # in a mission, keep the mission's words
			SpeechToText.set_vocabulary(RadioGrammar.new().vocabulary())
		_heard.text = "LISTENING..."
		SpeechToText.start()


func _stop() -> void:
	if SpeechToText.is_listening():
		SpeechToText.stop()


func _show(text: String) -> void:
	_heard.text = "HEARD: " + (text.to_upper() if not text.is_empty() else "-")

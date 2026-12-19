class_name TextToSpeechService
extends Node
## Unit voices (autoload [code]TextToSpeech[/code]): text is spoken by Piper and streamed
## into the player given to [method attach], which sits on the radio's audio bus.
##
## Piper starts with the first [method attach]. Where the Piper extension or its program is
## missing, [method is_available] is false and [method say] does nothing.

## [param text] started playing.
signal speaking_started(text: String)
## The voice went quiet after speaking.
signal speaking_finished
## Piper could not start.
signal error(message: String)

const _MODELS := "res://third_party/piper/voices/"
const _PROGRAMS: Dictionary[String, String] = {
	"Windows": "res://third_party/piper/win64/piper.exe",
	"Linux": "res://third_party/piper/linux/piper",
	"macOS": "res://third_party/piper/macos/piper",
}
## Seconds of audio buffered ahead.
const BUFFER_S := 0.35
## Seconds the buffer must stay drained before speech counts as finished.
const QUIET_S := 1.0
## Seconds to wait for a line's first audio before giving it up (Piper made none).
const START_TIMEOUT_S := 5.0
const _CATEGORY := "Speech"
const _DIGITS: PackedStringArray = [
	"zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"
]

# The digit groups after "grid", and words the voices say badly (with how to spell them).
static var _grid := RegEx.create_from_string("(?i)\\bgrid((?: +\\d+)+)")
static var _lima := RegEx.create_from_string("(?i)\\blima\\b")

## Voice ([method RadioVoices.ids]) of lines that name none or an unknown one.
@export var voice: String = RadioVoices.HQ

var _piper: Object = null  # the model speaking now
var _pipers: Dictionary[String, Object] = {}  # one Piper per model used, started on first use
var _stream := AudioStreamGenerator.new()
var _playback: AudioStreamGeneratorPlayback = null
var _speaking := false
var _audio_started := false
var _last_fill_s := 0.0
var _said_s := 0.0


func _ready() -> void:
	set_process(false)


## Piper is installed for this platform.
func is_available() -> bool:
	return ClassDB.class_exists("PiperTTS") and FileAccess.file_exists(_program())


## Start Piper and play its voice through [param player].
func attach(player: AudioStreamPlayer3D) -> bool:
	if not is_available():
		error.emit("Text to speech is not available.")
		return false
	_stream = AudioStreamGenerator.new()
	_stream.mix_rate = _sample_rate(_model(voice) + ".json")
	_stream.buffer_length = BUFFER_S
	player.stream = _stream
	player.play()
	_playback = player.get_stream_playback()
	for p: Object in _pipers.values():
		p.call("stop_stream")
	_pipers.clear()
	_piper = _start(_model(voice))
	if _piper == null:
		error.emit("Piper did not start.")
		return false
	# Start the other models now: loading one takes seconds, too long for a unit's first call.
	for v in RadioVoices.all():
		var model := _MODELS + str(v.get("model", ""))
		if not _pipers.has(model):
			_start(model)
	set_process(true)
	return true


## Speak [param text] in the voice [param voice_name] ([method RadioVoices.ids]; empty or
## unknown is [member voice]); false if no voice is running.
func say(text: String, voice_name := "") -> bool:
	if _piper == null or _playback == null:
		return false
	var v := RadioVoices.find(voice_name)
	if v.is_empty():
		v = RadioVoices.find(voice)
	var model := _MODELS + str(v.get("model", ""))
	var p: Object = _pipers[model] if _pipers.has(model) else _start(model)
	if p != null:
		_piper = p
	var speaker: int = v.get("speaker", -1)
	var said := spoken_form(text)
	var line := JSON.stringify({"text": said, "speaker": speaker}) if speaker >= 0 else said
	speaking_started.emit(text)
	_speaking = true
	_audio_started = false
	_said_s = Time.get_ticks_msec() / 1000.0
	var ok: bool = _piper.call("say_stream", line.replace("\n", " "))
	return ok


## [param text] as a voice should read it: a grid reference digit by digit ("grid 652 819" is
## "grid six five two, eight one nine", not "six hundred and fifty-two"), and "Lima" spelt so
## the voices do not break it in two ("Lee... ma").
static func spoken_form(text: String) -> String:
	var out := ""
	var at := 0
	for m in _grid.search_all(text):
		var groups := PackedStringArray()
		for g in m.get_string(1).split(" ", false):
			var digits := PackedStringArray()
			for i in g.length():
				digits.append(_DIGITS[g.unicode_at(i) - 48])
			groups.append(" ".join(digits))
		out += text.substr(at, m.get_start(1) - at) + " " + ", ".join(groups)
		at = m.get_end(1)
	return _lima.sub(out + text.substr(at), "Leemah", true)


## A voice is playing now.
func is_speaking() -> bool:
	return _speaking


func _process(_dt: float) -> void:
	for p: Object in _pipers.values():
		p.call("pump")
	if not _speaking:
		return
	var free := _playback.get_frames_available()
	var size := _stream.buffer_length * _stream.mix_rate
	var now := Time.get_ticks_msec() / 1000.0
	if not _audio_started:
		if free < size * 0.9:
			_audio_started = true
			_last_fill_s = now
		elif now - _said_s >= START_TIMEOUT_S:
			Log.warn(_CATEGORY, "No audio for a line; giving it up.")
			_speaking = false
			speaking_finished.emit()
	elif free < size * 0.5:
		_last_fill_s = now
	elif now - _last_fill_s >= QUIET_S:
		_speaking = false
		speaking_finished.emit()


func _exit_tree() -> void:
	for p: Object in _pipers.values():
		p.call("stop_stream")


# A Piper speaking [param model] into the shared stream, or null if it does not start (or
# the model's sample rate differs from the stream's).
func _start(model: String) -> Object:
	var config := model + ".json"
	if _sample_rate(config) != int(_stream.mix_rate):
		Log.warn(_CATEGORY, "Voice %s has another sample rate; not used." % model)
		return null
	var p: Object = ClassDB.instantiate("PiperTTS")
	var started: bool = p.call(
		"start_stream", _abs(_program()), _abs(model), _abs(config), int(_stream.mix_rate)
	)
	if not started:
		Log.error(_CATEGORY, "Piper did not start.")
		return null
	p.call("set_playback", _playback)
	_pipers[model] = p
	return p


static func _model(voice_id: String) -> String:
	return _MODELS + str(RadioVoices.find(voice_id).get("model", ""))


static func _program() -> String:
	return _PROGRAMS.get(OS.get_name(), "")


static func _sample_rate(config_path: String) -> int:
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(config_path))
	if j is Dictionary:
		var audio: Variant = (j as Dictionary).get("audio", {})
		var d: Dictionary = j
		var rate: int = d.get("sample_rate", (audio as Dictionary).get("sample_rate", 22050))
		return rate
	return 22050


static func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)

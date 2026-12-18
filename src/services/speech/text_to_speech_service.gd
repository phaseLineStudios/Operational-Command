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

## Voice models.
enum Voice { RYAN_HIGH, RYAN_MEDIUM, NORMAN_MEDIUM }

const _VOICES := "res://third_party/piper/voices"
const _VOICE_FILES: Dictionary[Voice, String] = {
	Voice.RYAN_HIGH: _VOICES + "/high-en-us/ryan/en_US-ryan-high.onnx",
	Voice.RYAN_MEDIUM: _VOICES + "/medium-en-us/ryan/en_US-ryan-medium.onnx",
	Voice.NORMAN_MEDIUM: _VOICES + "/medium-en-us/norman/en_US-norman-medium.onnx",
}
## Voices scripts ask for by name ([code]radio(text, {voice: "norman"})[/code]); the names
## are [constant RadioMessage.VOICES].
const VOICE_NAMES: Dictionary[String, Voice] = {
	"ryan": Voice.RYAN_HIGH,
	"norman": Voice.NORMAN_MEDIUM,
}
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

## Voice used from the next [method attach] on.
@export var voice: Voice = Voice.RYAN_HIGH

var _piper: Object = null  # the voice speaking now
var _pipers: Dictionary[Voice, Object] = {}  # one Piper per voice used, started on first use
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
	_stream.mix_rate = _sample_rate(_VOICE_FILES[voice] + ".json")
	_stream.buffer_length = BUFFER_S
	player.stream = _stream
	player.play()
	_playback = player.get_stream_playback()
	for p: Object in _pipers.values():
		p.call("stop_stream")
	_pipers.clear()
	_piper = _start(voice)
	if _piper == null:
		error.emit("Piper did not start.")
		return false
	set_process(true)
	return true


## Speak [param text] in the voice named [param voice_name] ([constant VOICE_NAMES]; empty
## or unknown is [member voice]); false if no voice is running.
func say(text: String, voice_name := "") -> bool:
	if _piper == null or _playback == null:
		return false
	var wanted: Voice = VOICE_NAMES.get(voice_name, voice)
	var p: Object = _pipers[wanted] if _pipers.has(wanted) else _start(wanted)
	if p != null:
		_piper = p
	speaking_started.emit(text)
	_speaking = true
	_audio_started = false
	_said_s = Time.get_ticks_msec() / 1000.0
	var ok: bool = _piper.call("say_stream", text)
	return ok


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


# A Piper speaking [param v] into the shared stream, or null if it does not start (or its
# model's sample rate differs from the stream's).
func _start(v: Voice) -> Object:
	var model := _VOICE_FILES[v]
	var config := model + ".json"
	if _sample_rate(config) != int(_stream.mix_rate):
		Log.warn(_CATEGORY, "Voice %s has another sample rate; not used." % Voice.find_key(v))
		return null
	var p: Object = ClassDB.instantiate("PiperTTS")
	var started: bool = p.call(
		"start_stream", _abs(_program()), _abs(model), _abs(config), int(_stream.mix_rate)
	)
	if not started:
		Log.error(_CATEGORY, "Piper did not start.")
		return null
	p.call("set_playback", _playback)
	_pipers[v] = p
	return p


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

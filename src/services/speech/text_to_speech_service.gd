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

var _piper: Object = null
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
	var model := _VOICE_FILES[voice]
	var config := model + ".json"
	_stream = AudioStreamGenerator.new()
	_stream.mix_rate = _sample_rate(config)
	_stream.buffer_length = BUFFER_S
	if _piper == null:
		_piper = ClassDB.instantiate("PiperTTS")
	var started: bool = _piper.call(
		"start_stream", _abs(_program()), _abs(model), _abs(config), int(_stream.mix_rate)
	)
	if not started:
		Log.error(_CATEGORY, "Piper did not start.")
		error.emit("Piper did not start.")
		return false
	player.stream = _stream
	player.play()
	_playback = player.get_stream_playback()
	_piper.call("set_playback", _playback)
	set_process(true)
	return true


## Speak [param text]; false if no voice is running.
func say(text: String) -> bool:
	if _piper == null or _playback == null:
		return false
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
	_piper.call("pump")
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
	if _piper != null:
		_piper.call("stop_stream")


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

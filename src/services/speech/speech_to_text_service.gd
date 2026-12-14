class_name SpeechToTextService
extends Node
## Speech recognition for push-to-talk (autoload [code]SpeechToText[/code]): records the
## microphone from the [code]Capture[/code] bus and runs it through Vosk, limited to the
## radio's words.
##
## The model is loaded by the first [method set_vocabulary] call (mission start). Where
## the Vosk extension is missing, [method is_available] is false and nothing is heard.

## The words heard so far while talking.
signal partial(text: String)
## The whole transmission, when talking stops.
signal result(text: String)
## Something is wrong with the microphone or the recogniser.
signal error(message: String)

## Bus with the microphone and an [AudioEffectCapture].
const CAPTURE_BUS := "Capture"
## Vosk model folder.
const MODEL_PATH := "res://third_party/vosk/small-en-us"
## Most audio frames fed to the recogniser per frame.
const MAX_FRAMES := 2048
const _CATEGORY := "Speech"

var _recogniser: Object = null
var _capture: AudioEffectCapture = null
var _microphone: AudioStreamPlayer = null
var _listening := false
var _transcript := SpeechTranscript.new()


func _ready() -> void:
	set_process(false)


## Vosk is installed for this platform.
func is_available() -> bool:
	return ClassDB.class_exists("Vosk")


## Limit recognition to [param words] (see [method RadioGrammar.vocabulary]); loads the model
## on first use. Words the model does not know are logged: they can never be heard.
func set_vocabulary(words: PackedStringArray) -> void:
	var missing := SpeechVocabulary.missing(words)
	if not missing.is_empty():
		Log.warn(_CATEGORY, "Speech model cannot hear: %s" % ", ".join(missing))
	if not is_available():
		return
	var list := JSON.stringify(words)
	if _recogniser == null:
		_recogniser = ClassDB.instantiate("Vosk")
		if _recogniser is Node:
			add_child(_recogniser as Node)  # freed with the service, not left stray
		_recogniser.call("init_wordlist", ProjectSettings.globalize_path(MODEL_PATH), list)
	else:
		_recogniser.call("set_wordlist", list)


## Start listening (push-to-talk pressed).
func start() -> void:
	if _listening:
		return
	if _recogniser == null or not _find_capture():
		error.emit("Speech recognition is not ready.")
		return
	_capture.clear_buffer()
	_transcript.reset()
	_listening = true
	set_process(true)


## Stop listening (push-to-talk released) and emit what was said.
func stop() -> void:
	if not _listening:
		return
	_listening = false
	set_process(false)
	var tail: String = _recogniser.call("result")
	var final := SpeechTranscript.result_text(tail)
	if not final.is_empty():
		_transcript.commit(final)
	var text := _transcript.text()
	if not text.is_empty():
		result.emit(text)


## Talking now.
func is_listening() -> bool:
	return _listening


func _process(_dt: float) -> void:
	var frames := mini(_capture.get_frames_available(), MAX_FRAMES)
	if frames <= 0:
		return
	var before := _transcript.text()
	var done: bool = _recogniser.call("accept_wave_form_stereo_float", _capture.get_buffer(frames))
	if done:
		var final_raw: String = _recogniser.call("result")
		_transcript.commit(SpeechTranscript.result_text(final_raw))
	else:
		var partial_raw: String = _recogniser.call("partial_result")
		_transcript.update_partial(SpeechTranscript.result_text(partial_raw))
	if _transcript.text() != before:
		partial.emit(_transcript.text())


# The microphone plays into the capture bus from the first push-to-talk on.
func _find_capture() -> bool:
	if _capture != null:
		return true
	if _microphone == null:
		_microphone = AudioStreamPlayer.new()
		_microphone.stream = AudioStreamMicrophone.new()
		_microphone.bus = CAPTURE_BUS
		add_child(_microphone)
		_microphone.play()
	var bus := AudioServer.get_bus_index(CAPTURE_BUS)
	for i in AudioServer.get_bus_effect_count(bus) if bus >= 0 else 0:
		var effect := AudioServer.get_bus_effect(bus, i)
		if effect is AudioEffectCapture:
			_capture = effect
			return true
	Log.error(_CATEGORY, "No AudioEffectCapture on bus '%s'." % CAPTURE_BUS)
	return false

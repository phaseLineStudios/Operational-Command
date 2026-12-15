class_name SpeechToTextService
extends Node
## Speech recognition for push-to-talk (autoload [code]SpeechToText[/code]): records the
## microphone from the [code]Capture[/code] bus and runs it through Vosk, limited to the
## radio's words.
##
## The model is loaded by the first [method set_vocabulary] call (mission start). Where
## the Vosk extension is missing, [method is_available] is false and nothing is heard.
##
## Sound quieter than the player's noise gate (settings) reaches the recogniser as silence.
## [method monitor] keeps the microphone measured without recognising, for a level meter.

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
## The noise gate at 100%, in dB; at 0% it is off.
const GATE_MAX_DB := -20.0
## The noise gate just above 0%, in dB.
const GATE_MIN_DB := -60.0
const _CATEGORY := "Speech"

var _recogniser: Object = null
var _capture: AudioEffectCapture = null
var _microphone: AudioStreamPlayer = null
var _listening := false
var _transcript := SpeechTranscript.new()
var _monitoring := false
var _gate := 0.0
var _level := 0.0


func _ready() -> void:
	set_process(false)
	add_to_group(SettingsFile.GROUP)
	apply_settings(SettingsFile.open())


## Take the noise gate from [param cfg].
func apply_settings(cfg: ConfigFile) -> void:
	var pct: float = SettingsFile.value(cfg, "audio/mic_gate")
	_gate = gate_level(pct)


## The noise gate's amplitude (0–1) for [param pct]; 0 when off.
static func gate_level(pct: float) -> float:
	if pct <= 0.0:
		return 0.0
	return db_to_linear(lerpf(GATE_MIN_DB, GATE_MAX_DB, clampf(pct, 0.0, 100.0) / 100.0))


## Measure the microphone (for a level meter) while [param on], without recognising; false
## when there is no microphone capture.
func monitor(on: bool) -> bool:
	if on and not _find_capture():
		return false
	_monitoring = on
	_level = 0.0
	set_process(_listening or _monitoring)
	return true


## The microphone's loudest sample (0–1) in the last frame, while monitoring or listening.
func input_level() -> float:
	return _level


## The noise gate's amplitude (0–1); 0 when off.
func gate() -> float:
	return _gate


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


## A vocabulary is loaded (the model is ready to listen).
func has_vocabulary() -> bool:
	return _recogniser != null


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
	set_process(_monitoring)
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
	var buffer := _capture.get_buffer(frames)
	_level = peak(buffer)
	if not _listening:
		return
	if _level < _gate:
		buffer.fill(Vector2.ZERO)  # below the gate: silence
	var before := _transcript.text()
	var done: bool = _recogniser.call("accept_wave_form_stereo_float", buffer)
	if done:
		var final_raw: String = _recogniser.call("result")
		_transcript.commit(SpeechTranscript.result_text(final_raw))
	else:
		var partial_raw: String = _recogniser.call("partial_result")
		_transcript.update_partial(SpeechTranscript.result_text(partial_raw))
	if _transcript.text() != before:
		partial.emit(_transcript.text())


## The loudest sample in [param buffer] (stereo frames), 0–1.
static func peak(buffer: PackedVector2Array) -> float:
	var top := 0.0
	for f in buffer:
		top = maxf(top, maxf(absf(f.x), absf(f.y)))
	return top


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

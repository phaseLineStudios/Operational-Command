class_name SpeechToTextService
extends Node
## Speech recognition for push-to-talk (autoload [code]SpeechToText[/code]): pulls the
## microphone from its own [AudioStreamMicrophone] playback and runs it through Vosk, limited
## to the radio's words. Vosk recognises on its own thread (the extension's [code]push[/code]
## only queues the sound), at the mix rate; it resamples to its model's rate itself.
##
## Not through a bus with an [AudioEffectCapture] (on surround output every speaker pair
## writes into the capture: the voice arrived with three silent copies), and not with
## [method AudioServer.get_input_frames] (it waits on the audio thread per sample: with the
## table's sound playing one read took seconds, and the game fell to 1 fps).
##
## The microphone is open only while listening or monitoring, and reopened at every
## push-to-talk: Godot's microphone stream reads its ~4 s ring buffer with a position that
## never follows the device's writing, so a stream left open drifts until it plays the sound
## of seconds ago (the last transmission). Opening it starts both at the ring's start.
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

## Vosk model folder.
const MODEL_PATH := "res://third_party/vosk/small-en-us"
## The noise gate at 100%, in dB; at 0% it is off.
const GATE_MAX_DB := -20.0
## The noise gate just above 0%, in dB.
const GATE_MIN_DB := -60.0
## Where [member save_transmissions] writes: one WAV per transmission plus [code]heard.tsv[/code].
const RECORD_DIR := "user://speech_recordings"
const _CATEGORY := "Speech"

## Debug: save each transmission's microphone sound (before the gate) to [constant RECORD_DIR].
var save_transmissions := false

var _recogniser: Object = null
var _mic: AudioStreamPlayback = null
var _mic_us := 0
var _listening := false
var _finishing := false  # released; the recogniser is still on the last sound
var _transcript := SpeechTranscript.new()
var _monitoring := false
var _gate := 0.0
var _level := 0.0
var _talk_peak := 0.0
var _talk_start_ms := 0
var _heard_frames := 0
var _recording := PackedFloat32Array()


func _ready() -> void:
	set_process(false)
	process_mode = Node.PROCESS_MODE_ALWAYS  # the mic test runs in the pause menu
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
	if on and not _monitoring and not _open_input():
		return false
	_monitoring = on
	_level = 0.0
	_close_input_if_idle()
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
		var model := ProjectSettings.globalize_path(MODEL_PATH)
		_recogniser.call("init_wordlist", model, list, AudioServer.get_mix_rate())
	else:
		_recogniser.call("set_wordlist", list)


## A vocabulary is loaded (the model is ready to listen).
func has_vocabulary() -> bool:
	return _recogniser != null


## Start listening (push-to-talk pressed).
func start() -> void:
	if _listening:
		return
	if _recogniser == null or not _open_input():  # reopened: in step with the device
		error.emit("Speech recognition is not ready.")
		return
	if _finishing:  # pressed again right away: the last transmission comes first
		_recogniser.call("wait")
		_complete()
	_transcript.reset()
	_talk_peak = 0.0
	_talk_start_ms = Time.get_ticks_msec()
	_heard_frames = 0
	_recording.clear()
	_recogniser.call("start")
	_listening = true


## Stop listening (push-to-talk released); [signal result] follows once the recogniser has
## the last sound, a frame or two later.
func stop() -> void:
	if not _listening:
		return
	_listening = false
	_recogniser.call("finish")
	_finishing = true
	_close_input_if_idle()


## Talking now.
func is_listening() -> bool:
	return _listening


# The recogniser has the whole transmission: log, save and emit it.
func _complete() -> void:
	_finishing = false
	_take_results()
	var text := _transcript.text()
	(
		Log
		. info(
			_CATEGORY,
			(
				'Transmission %.1f s, %.1f s of sound at %d Hz, loudest %d dB, heard "%s"'
				% [
					(Time.get_ticks_msec() - _talk_start_ms) / 1000.0,
					_heard_frames / AudioServer.get_mix_rate(),
					roundi(AudioServer.get_mix_rate()),
					roundi(linear_to_db(maxf(_talk_peak, 0.00001))),
					text,
				]
			)
		)
	)
	if save_transmissions:
		_save_recording(text)
	if not text.is_empty():
		result.emit(text)


func _process(_dt: float) -> void:
	if _finishing and _recogniser.call("is_finished"):
		_complete()
	if not (_listening or _monitoring):
		return
	# The playback gives the sound since the last pull at the mix rate, however long the frame.
	var now := Time.get_ticks_usec()
	var frames := floori((now - _mic_us) * AudioServer.get_mix_rate() / 1000000.0)
	if frames <= 0:
		return
	_mic_us += roundi(frames * 1000000.0 / AudioServer.get_mix_rate())
	var buffer := _mic.mix_audio(1.0, frames)
	if not _listening:
		_level = peak(buffer)
		return
	_level = _recogniser.call("push", buffer, _gate)  # queued; below the gate as silence
	_talk_peak = maxf(_talk_peak, _level)
	_heard_frames += buffer.size()
	if save_transmissions:
		for f in buffer:
			_recording.append((f.x + f.y) * 0.5)
	var before := _transcript.text()
	_take_results()
	var guess: String = _recogniser.call("partial")
	if not guess.is_empty():
		_transcript.update_partial(SpeechTranscript.result_text(guess))
	if _transcript.text() != before:
		partial.emit(_transcript.text())


# Commit the pieces the recogniser settled on since the last call.
func _take_results() -> void:
	var settled: PackedStringArray = _recogniser.call("take_results")
	for raw in settled:
		_transcript.commit(SpeechTranscript.result_text(raw))


## The loudest sample in [param buffer] (stereo frames), 0–1 (the level meter; while
## listening the extension measures it).
static func peak(buffer: PackedVector2Array) -> float:
	var top := 0.0
	for f in buffer:
		top = maxf(top, maxf(absf(f.x), absf(f.y)))
	return top


# One transmission as 16-bit mono WAV, and a line naming it and what was heard.
func _save_recording(heard: String) -> void:
	DirAccess.make_dir_recursive_absolute(RECORD_DIR)
	var name := "%s.wav" % Time.get_datetime_string_from_system().replace(":", "-")
	var pcm := PackedByteArray()
	pcm.resize(_recording.size() * 2)
	for i in _recording.size():
		pcm.encode_s16(i * 2, clampi(roundi(_recording[i] * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = roundi(AudioServer.get_mix_rate())
	wav.data = pcm
	wav.save_to_wav(RECORD_DIR.path_join(name))
	var index_path := RECORD_DIR.path_join("heard.tsv")
	var index := FileAccess.open(
		index_path,
		FileAccess.READ_WRITE if FileAccess.file_exists(index_path) else FileAccess.WRITE
	)
	index.seek_end()
	index.store_line("%s\t%s" % [name, heard])
	Log.info(_CATEGORY, "Saved %s" % ProjectSettings.globalize_path(RECORD_DIR.path_join(name)))
	_recording.clear()


# (Re)open the microphone: a fresh device stream, read from the start of its ring buffer.
func _open_input() -> bool:
	if _mic == null:
		_mic = AudioStreamMicrophone.new().instantiate_playback()
		if _mic == null:
			Log.error(_CATEGORY, "Cannot open the microphone.")
			return false
	_mic.stop()
	_mic.start()
	if not _mic.is_playing():
		Log.error(_CATEGORY, "Cannot open the microphone.")
		return false
	_mic_us = Time.get_ticks_usec()
	set_process(true)
	return true


func _close_input_if_idle() -> void:
	if _mic != null and not _listening and not _monitoring:
		_mic.stop()

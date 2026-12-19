class_name SpeechToTextService
extends Node
## Speech recognition for push-to-talk (autoload [code]SpeechToText[/code]): pulls the
## microphone from its own [AudioStreamMicrophone] playback and runs it through Vosk, limited
## to the radio's words. Not through a bus with an [AudioEffectCapture] (on surround output
## every speaker pair writes into the capture: the voice arrived with three silent copies),
## and not with [method AudioServer.get_input_frames] (it waits on the audio thread per sample:
## with the table's sound playing one read took seconds, and the game fell to 1 fps).
##
## Once opened, the microphone is pulled every frame so no backlog builds up; it is only
## measured and recognised while listening or monitoring.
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
## The sample rate vosk_gd builds its recogniser for; the mix is resampled to it.
const RECOGNISER_RATE := 44100.0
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
	if on and not _open_input():
		return false
	_monitoring = on
	_level = 0.0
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
	if _recogniser == null or not _open_input():
		error.emit("Speech recognition is not ready.")
		return
	_transcript.reset()
	_talk_peak = 0.0
	_talk_start_ms = Time.get_ticks_msec()
	_heard_frames = 0
	_recording.clear()
	_listening = true


## Stop listening (push-to-talk released) and emit what was said.
func stop() -> void:
	if not _listening:
		return
	_listening = false
	var tail: String = _recogniser.call("result")
	var final := SpeechTranscript.result_text(tail)
	if not final.is_empty():
		_transcript.commit(final)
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


## Talking now.
func is_listening() -> bool:
	return _listening


func _process(_dt: float) -> void:
	# The playback gives the sound since the last pull at the mix rate, however long the frame.
	var now := Time.get_ticks_usec()
	var frames := floori((now - _mic_us) * AudioServer.get_mix_rate() / 1000000.0)
	if frames <= 0:
		return
	_mic_us += roundi(frames * 1000000.0 / AudioServer.get_mix_rate())
	var buffer := _mic.mix_audio(1.0, frames)
	if not (_listening or _monitoring):
		return
	_level = peak(buffer)
	if not _listening:
		return
	_talk_peak = maxf(_talk_peak, _level)
	_heard_frames += buffer.size()
	if save_transmissions:
		for f in buffer:
			_recording.append((f.x + f.y) * 0.5)
	if _level < _gate:
		buffer.fill(Vector2.ZERO)  # below the gate: silence
	var before := _transcript.text()
	var sound := for_recogniser(buffer, AudioServer.get_mix_rate())
	var done: bool = _recogniser.call("accept_wave_form_stereo_float", sound)
	if done:
		var final_raw: String = _recogniser.call("result")
		_transcript.commit(SpeechTranscript.result_text(final_raw))
	else:
		var partial_raw: String = _recogniser.call("partial_result")
		_transcript.update_partial(SpeechTranscript.result_text(partial_raw))
	if _transcript.text() != before:
		partial.emit(_transcript.text())


## [param buffer] (stereo frames at [param rate] Hz) as the recogniser takes it: both channels
## mixed into the left one (it reads only that, and some microphones record on one side),
## resampled to [constant RECOGNISER_RATE].
static func for_recogniser(buffer: PackedVector2Array, rate: float) -> PackedVector2Array:
	var step := rate / RECOGNISER_RATE
	var n := floori(buffer.size() * RECOGNISER_RATE / rate)
	var out := PackedVector2Array()
	out.resize(n)
	# shortcut: each chunk is resampled on its own (the fraction between chunks is dropped,
	# under a sample per frame); carry the phase over if recognition ever needs it.
	var last := buffer.size() - 1
	for j in n:
		var at := j * step
		var i := floori(at)
		var a := buffer[i]
		var b := buffer[mini(i + 1, last)]
		var v := lerpf(a.x + a.y, b.x + b.y, at - i) * 0.5
		out[j] = Vector2(v, v)
	return out


## The loudest sample in [param buffer] (stereo frames), 0–1.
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


# The microphone is opened by the first push-to-talk or level meter and stays open.
func _open_input() -> bool:
	if _mic != null:
		return true
	_mic = AudioStreamMicrophone.new().instantiate_playback()
	if _mic == null:
		Log.error(_CATEGORY, "Cannot open the microphone.")
		return false
	_mic.start()
	_mic_us = Time.get_ticks_usec()
	set_process(true)
	return true

class_name TableRadio
extends Node
## The field radio: push-to-talk opens the microphone to speech recognition and what is heard
## goes out on the mission's [RadioNet]; unit messages are spoken through the radio's speaker
## with static under them and a squelch click after. The signal fades in and out a little.

## Push-to-talk was pressed ([code]true[/code]) or released.
signal talking(on: bool)
## The words recognised so far while talking.
signal partial_heard(text: String)
## A whole transmission went out, spoken or typed.
signal heard(text: String)
## A unit transmitted [param text]; [param speaker] is its callsign (empty for a plain message).
signal replied(speaker: String, text: String)

## Lowest signal strength a fade reaches, 0..1.
const MIN_SIGNAL := 0.3
## Chance per second that the signal fades.
const FADE_CHANCE := 0.15
## How fast the signal follows its target, per second.
const FADE_RATE := 2.0
## Radio bus effects modulated by the signal.
const LOW_PASS := 1
const DISTORTION := 2
const BASE_CUTOFF_HZ := 2800.0
const BASE_DRIVE := 0.15
## How much louder than the static the jamming is, dB.
const JAM_DB := 12.0

## Speaker for unit voices.
@export var voice: AudioStreamPlayer3D
## Static under a transmission.
@export var noise: AudioStreamPlayer3D
## Squelch at the end of a transmission.
@export var squelch: AudioStreamPlayer3D
## What the net sounds like jammed, played by [member noise] in place of its static.
@export var jamming: AudioStream

var _net: RadioNet
var _talking := false
var _signal := 1.0
var _target := 1.0
var _fade_s := 0.0
var _bus := -1
var _noise_db := 0.0
var _static_db := 0.0  # the static's volume from the settings, before any jamming
var _static: AudioStream  # the noise player's own stream


func _ready() -> void:
	_bus = AudioServer.get_bus_index(&"Radio")
	SpeechToText.partial.connect(_on_partial)
	SpeechToText.result.connect(send)
	SpeechToText.error.connect(_on_speech_error)
	TextToSpeech.speaking_finished.connect(_end_transmission)
	_noise_db = noise.volume_db if noise else 0.0
	_static = noise.stream if noise else null
	add_to_group(SettingsFile.GROUP)
	apply_settings(SettingsFile.open())


## Take the static level from [param cfg].
func apply_settings(cfg: ConfigFile) -> void:
	var pct: float = SettingsFile.value(cfg, "audio/radio_static")
	_static_db = _noise_db + linear_to_db(maxf(pct / 100.0, 0.0001))
	if noise:
		noise.volume_db = _static_db + (JAM_DB if _net and _net.is_jammed() else 0.0)


## Put the radio on [param net]: speech recognition learns its words, unit voices start.
func tune(net: RadioNet) -> void:
	_net = net
	net.message_sent.connect(_on_message_sent)
	net.jamming_changed.connect(_on_jamming)
	if SpeechToText.is_available():
		SpeechToText.set_vocabulary(net.grammar.vocabulary())
	if TextToSpeech.is_available():
		TextToSpeech.attach(voice)


## Transmit [param text] as if spoken (recognised speech, or typed).
func send(text: String) -> void:
	if _net == null or text.strip_edges().is_empty():
		return
	_net.transmit(text)
	heard.emit(text)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"ptt"):
		_set_talking(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_released(&"ptt"):
		_set_talking(false)
		get_viewport().set_input_as_handled()


func _set_talking(on: bool) -> void:
	if on == _talking:
		return
	_talking = on
	if on:
		SpeechToText.start()
	else:
		SpeechToText.stop()
	talking.emit(on)


func _process(delta: float) -> void:
	if _bus < 0:
		return
	_fade_s += delta
	if _fade_s >= 1.0:
		_fade_s = 0.0
		var fades := randf() < FADE_CHANCE
		_target = randf_range(MIN_SIGNAL, MIN_SIGNAL + 0.2) if fades else randf_range(0.7, 1.0)
	_signal = lerpf(_signal, _target, minf(delta * FADE_RATE, 1.0))
	var low_pass := AudioServer.get_bus_effect(_bus, LOW_PASS) as AudioEffectLowPassFilter
	if low_pass:
		low_pass.cutoff_hz = lerpf(1200.0, BASE_CUTOFF_HZ, _signal)
	var distortion := AudioServer.get_bus_effect(_bus, DISTORTION) as AudioEffectDistortion
	if distortion:
		distortion.drive = lerpf(BASE_DRIVE * 3.0, BASE_DRIVE, _signal)
	AudioServer.set_bus_volume_db(_bus, lerpf(-8.0, -2.5, _signal))


func _on_message_sent(message: RadioMessage) -> void:
	replied.emit(message.speaker(), message.written())
	if not TextToSpeech.say(message.spoken(), message.voice):
		return  # no voice: the message is only written down
	_net.on_air = true
	noise.play()


func _end_transmission() -> void:
	if _net:
		_net.on_air = false
	if _net == null or not _net.is_jammed():
		noise.stop()
	squelch.play()


# Jamming: the jammer over the net until it clears, then the plain static again.
func _on_jamming(on: bool) -> void:
	noise.stream = jamming if on and jamming else _static
	noise.volume_db = _static_db + (JAM_DB if on else 0.0)
	if on or (_net and _net.on_air):
		noise.play()
	else:
		noise.stop()


func _on_partial(text: String) -> void:
	partial_heard.emit(text)


func _on_speech_error(message: String) -> void:
	Log.warn("radio", message)


func _exit_tree() -> void:
	_set_talking(false)
	noise.stop()  # a loop still playing at quit keeps its stream alive
	noise.stream = null

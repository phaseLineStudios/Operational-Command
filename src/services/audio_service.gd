class_name AudioService
extends Node
## Menu music and interface sounds, and the player's volume, mute and device settings (applied
## at start).

## Music buses fade over this many seconds by default.
const FADE_S := 0.5
## Buses the settings show.
const BUSES: Array[StringName] = [&"Master", &"Environment", &"Music", &"SFX", &"UI", &"Radio"]

## The menu music loop.
var menu_music: AudioStream = preload("res://audio/music/mus_main_menu_loop.wav")

var _ui := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _fade: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.bus = &"UI"
	_music.bus = &"Music"
	add_child(_ui)
	add_child(_music)
	apply(SettingsFile.open())


## Apply the audio settings in [param cfg].
func apply(cfg: ConfigFile) -> void:
	for bus in BUSES:
		var volume: float = cfg.get_value("audio", "%s_vol" % bus, 1.0)
		var mute: bool = cfg.get_value("audio", "%s_mute" % bus, false)
		set_bus(bus, volume, mute)
	var output: String = cfg.get_value("audio", "output_device", "")
	if output in AudioServer.get_output_device_list():
		AudioServer.output_device = output
	var input: String = cfg.get_value("audio", "input_device", "")
	if input in AudioServer.get_input_device_list():
		AudioServer.input_device = input


## Set [param bus] to [param volume] (linear 0–1) and [param mute].
static func set_bus(bus: StringName, volume: float, mute: bool) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		return
	AudioServer.set_bus_volume_db(i, linear_to_db(clampf(volume, 0.0, 1.0)))
	AudioServer.set_bus_mute(i, mute)


## Play one of [param sounds] at random on the UI bus, its pitch up to [param pitch_spread] off.
func play_ui(sounds: Array[AudioStream], pitch_spread := 0.05) -> void:
	if sounds.is_empty():
		return
	_ui.stream = sounds.pick_random()
	_ui.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	_ui.play()


## Fade [param stream] in as the music (nothing changes if it already plays).
func play_music(stream: AudioStream, fade_s := FADE_S) -> void:
	if _music.stream == stream and _music.playing:
		return
	_fade_to(-80.0, fade_s if _music.playing else 0.0)
	await _fade.finished
	_music.stream = stream
	_music.play()
	_fade_to(0.0, fade_s)


## Fade the music out.
func stop_music(fade_s := FADE_S) -> void:
	if not _music.playing:
		return
	_fade_to(-80.0, fade_s)
	await _fade.finished
	_music.stop()
	_music.stream = null


func _fade_to(db: float, seconds: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_music, "volume_db", db, maxf(seconds, 0.01))


func _exit_tree() -> void:
	_music.stream = null
	_ui.stream = null

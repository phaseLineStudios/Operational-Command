class_name AudioService
extends Node
## Menu music and interface sounds, and the player's volume, mute and device settings (applied
## at start and from the settings screen). In the background the sound plays on, gets quieter or
## goes quiet, as the player chose.

## Music buses fade over this many seconds by default.
const FADE_S := 0.5
## Buses the settings show.
const BUSES: Array[StringName] = [&"Master", &"Environment", &"Music", &"SFX", &"UI", &"Radio"]
## Master volume factor while the game is in the background and set to lower the volume.
const BACKGROUND_FACTOR := 0.25

## The menu music loop.
var menu_music: AudioStream = preload("res://audio/music/mus_main_menu_loop.wav")

var _ui := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _fade: Tween
var _master := 1.0
var _master_mute := false
## [code]audio/unfocused[/code]: 0 keep playing, 1 lower, 2 mute.
var _unfocused := 0
var _focused := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.bus = &"UI"
	_music.bus = &"Music"
	add_child(_ui)
	add_child(_music)
	add_to_group(SettingsFile.GROUP)
	apply_settings(SettingsFile.open())


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		_set_master()


## Apply the audio settings in [param cfg].
func apply_settings(cfg: ConfigFile) -> void:
	for bus in BUSES:
		var volume: float = cfg.get_value("audio", "%s_vol" % bus, 1.0)
		var mute: bool = cfg.get_value("audio", "%s_mute" % bus, false)
		set_bus(bus, volume, mute)
		if bus == &"Master":
			_master = volume
			_master_mute = mute
	_unfocused = SettingsFile.value(cfg, "audio/unfocused")
	_set_master()
	var output: String = cfg.get_value("audio", "output_device", "")
	if output in AudioServer.get_output_device_list():
		AudioServer.output_device = output
	var input: String = cfg.get_value("audio", "input_device", "")
	if input in AudioServer.get_input_device_list():
		AudioServer.input_device = input


# the master bus, quieter or muted in the background when the player asked for it
func _set_master() -> void:
	var away := not _focused
	var factor := BACKGROUND_FACTOR if away and _unfocused == 1 else 1.0
	set_bus(&"Master", _master * factor, _master_mute or (away and _unfocused == 2))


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

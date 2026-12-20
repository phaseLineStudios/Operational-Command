class_name ScriptSoundPlayer
extends Node
## Plays the sounds a mission script asks for ([ScriptSounds]): one player per sound name, so a
## script can stop or restart it.

## Distance, in metres, at which a placed sound plays at its own volume: the game's distant
## sounds are recorded far off. Twice as far is 6 dB quieter, and duller.
const AS_RECORDED_M := 500.0

## Mixer bus of the sounds.
@export var bus := &"Environment"

var _players: Dictionary[String, Node] = {}  # AudioStreamPlayer or AudioStreamPlayer3D


## Play what [param sounds] asks for.
func listen(sounds: ScriptSounds) -> void:
	sounds.played.connect(_play)
	sounds.played_at.connect(_play_at)
	sounds.stopped.connect(_stop)


## Where a sound [param place] (azimuth, elevation in degrees, distance in metres) is around
## [param from]: north is -Z, the way the map's top lies on the table.
static func position_of(place: Vector3, from: Vector3) -> Vector3:
	var az := deg_to_rad(place.x)
	var el := deg_to_rad(place.y)
	var dir := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	return from + dir * maxf(place.z, 1.0)


func _play(sound_name: String, path: String, loop: bool, volume_db: float) -> void:
	var player := _player(sound_name, path, false) as AudioStreamPlayer
	if player:
		player.set_meta(&"loop", loop)
		player.volume_db = volume_db
		player.play()


func _play_at(
	sound_name: String, path: String, loop: bool, volume_db: float, place: Vector3
) -> void:
	var player := _player(sound_name, path, true) as AudioStreamPlayer3D
	if player == null:
		return
	var camera := get_viewport().get_camera_3d()
	player.position = position_of(place, camera.global_position if camera else Vector3.ZERO)
	player.set_meta(&"loop", loop)
	player.volume_db = volume_db
	player.play()


# The player for [param sound_name] with [param path] loaded, made 3D or flat as asked.
func _player(sound_name: String, path: String, placed: bool) -> Node:
	var stream := load(path) as AudioStream
	if stream == null:
		Log.warn("audio", "Could not load sound %s" % path)
		return null
	var old: Node = _players.get(sound_name)
	if old and (old is AudioStreamPlayer3D) != placed:
		_stop(sound_name)
		old.queue_free()
		old = null
	if old == null:
		if placed:
			var p3 := AudioStreamPlayer3D.new()
			p3.bus = bus
			p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			p3.unit_size = AS_RECORDED_M  # gain AS_RECORDED_M / distance; far also filters
			p3.max_db = 0.0
			p3.max_distance = 0.0  # never cut off
			p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
			p3.finished.connect(_on_finished.bind(sound_name))
			old = p3
		else:
			var p := AudioStreamPlayer.new()
			p.bus = bus
			p.finished.connect(_on_finished.bind(sound_name))
			old = p
		add_child(old)
		_players[sound_name] = old
	old.set(&"stream", stream)
	return old


func _stop(sound_name: String) -> void:
	var player: Node = _players.get(sound_name)
	if player:
		player.set_meta(&"loop", false)
		player.call(&"stop")


func _on_finished(sound_name: String) -> void:
	var player: Node = _players.get(sound_name)
	if player and player.get_meta(&"loop", false):
		player.call(&"play")

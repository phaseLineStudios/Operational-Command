class_name ScriptSoundPlayer
extends Node
## Plays the sounds a mission script asks for ([ScriptSounds]): one player per sound name, so a
## script can stop or restart it.

## Mixer bus of the sounds.
@export var bus := &"Environment"

var _players: Dictionary[String, AudioStreamPlayer] = {}


## Play what [param sounds] asks for.
func listen(sounds: ScriptSounds) -> void:
	sounds.played.connect(_play)
	sounds.stopped.connect(_stop)


func _play(sound_name: String, path: String, loop: bool, volume_db: float) -> void:
	var stream := load(path) as AudioStream
	if stream == null:
		Log.warn("audio", "Could not load sound %s" % path)
		return
	var player: AudioStreamPlayer = _players.get(sound_name)
	if player == null:
		player = AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		_players[sound_name] = player
		player.finished.connect(_on_finished.bind(sound_name))
	player.set_meta(&"loop", loop)
	player.stream = stream
	player.volume_db = volume_db
	player.play()


func _stop(sound_name: String) -> void:
	var player: AudioStreamPlayer = _players.get(sound_name)
	if player:
		player.set_meta(&"loop", false)
		player.stop()


func _on_finished(sound_name: String) -> void:
	var player: AudioStreamPlayer = _players.get(sound_name)
	if player and player.get_meta(&"loop", false):
		player.play()

class_name CombatSounds
extends Node
## The fighting heard from the tent: artillery going out and landing, and a distant combat loop
## that runs while units fire and fades a while after the last shot.

## Overlapping artillery sounds of one kind.
const POLYPHONY := 16

## Seconds after the last shot before the combat loop stops.
@export_range(0.0, 30.0, 0.1) var fade_s := 5.0
## Played when a battery fires.
@export var sound_outgoing: Array[AudioStream]
## Played when a round lands.
@export var sound_impact: Array[AudioStream]
## Looped while units fire.
@export var sound_combat: Array[AudioStream]
## Mixer bus of every sound here.
@export var bus := &"Environment"

## The combat loop is playing.
var fighting := false
var _outgoing := AudioStreamPlayer.new()
var _impact := AudioStreamPlayer.new()
var _combat := AudioStreamPlayer.new()
var _quiet := Timer.new()


func _ready() -> void:
	for player: AudioStreamPlayer in [_outgoing, _impact, _combat]:
		player.bus = bus
		add_child(player)
	for player: AudioStreamPlayer in [_outgoing, _impact]:
		var stream := AudioStreamPolyphonic.new()
		stream.polyphony = POLYPHONY
		player.stream = stream
	_combat.finished.connect(_loop)
	_quiet.one_shot = true
	_quiet.timeout.connect(_stop)
	add_child(_quiet)


## Play what happens in [param events].
func listen(events: SimEvents) -> void:
	events.rounds_shot.connect(_play_on.bind(_outgoing, sound_outgoing).unbind(2))
	events.round_impact.connect(_play_on.bind(_impact, sound_impact).unbind(2))
	events.unit_fired.connect(_on_fired.unbind(3))


func _play_on(player: AudioStreamPlayer, sounds: Array[AudioStream]) -> void:
	if sounds.is_empty():
		return
	if not player.playing:
		player.play()
	var sound: AudioStream = sounds.pick_random()
	(player.get_stream_playback() as AudioStreamPlaybackPolyphonic).play_stream(sound)


func _on_fired() -> void:
	if not fighting:
		fighting = true
		_loop()
	_quiet.start(fade_s)


func _loop() -> void:
	if fighting and not sound_combat.is_empty():
		_combat.stream = sound_combat.pick_random()
		_combat.play()


func _stop() -> void:
	fighting = false
	_combat.stop()


func _exit_tree() -> void:
	for player: AudioStreamPlayer in [_outgoing, _impact, _combat]:
		player.stop()
		player.stream = null

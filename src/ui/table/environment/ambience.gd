class_name Ambience
extends Node
## Sounds outside the tent: a day or night loop, rain or snow, wind, and now and then a one-shot
## (birds, thunder while it rains). Loops crossfade when they change.

## Seconds a crossfade takes.
@export_range(0.1, 20.0, 0.1) var crossfade_time := 4.0
## Play the random one-shots in [member ambient_sfx].
@export var enable_ambient_sfx := true
## Shortest wait between one-shots, in seconds.
@export_range(0.0, 600.0, 0.1) var ambient_sfx_interval_min := 20.0
## Longest wait between one-shots, in seconds.
@export_range(0.0, 600.0, 0.1) var ambient_sfx_interval_max := 60.0
## Thunder while it rains or snows.
@export var enable_thunder := true
## Shortest wait between thunder, in seconds.
@export_range(0.0, 600.0, 0.1) var thunder_interval_min := 15.0
## Longest wait between thunder, in seconds.
@export_range(0.0, 600.0, 0.1) var thunder_interval_max := 45.0

@export_category("Sounds")
## Day loops (06:00 to 19:00).
@export var sound_ambient_day: Array[AudioStream]
## Night loops.
@export var sound_ambient_night: Array[AudioStream]
## One-shots.
@export var ambient_sfx: Array[AudioStream]

@export_group("Weather")
## Light rain loops (under 4 mm/h).
@export var sound_rain_light: Array[AudioStream]
## Heavy rain loops.
@export var sound_rain_heavy: Array[AudioStream]
## Snow loops (December to February when it rains; none means rain sounds).
@export var sound_snow: Array[AudioStream]
## Light wind loops (2 to 8 m/s).
@export var sound_wind_light: Array[AudioStream]
## Strong wind loops.
@export var sound_wind_heavy: Array[AudioStream]
## Thunder.
@export var sound_thunder: Array[AudioStream]

var _day := -1
var _wet := false

@onready var _ambient: Array[AudioStreamPlayer] = [$Ambient/StreamA, $Ambient/StreamB]
@onready var _precip: Array[AudioStreamPlayer] = [
	$WeatherPrecipitation/StreamA, $WeatherPrecipitation/StreamB
]
@onready var _wind: Array[AudioStreamPlayer] = [$WeatherWind/StreamA, $WeatherWind/StreamB]
@onready var _sfx: AudioStreamPlayer = $SfxAmbient
@onready var _thunder: AudioStreamPlayer = $SfxThunder


func _ready() -> void:
	_repeat(ambient_sfx_interval_min, ambient_sfx_interval_max, _on_ambient_sfx)
	_repeat(thunder_interval_min, thunder_interval_max, _on_thunder)


## Day or night loop for [param hour].
func set_hour(hour: int) -> void:
	var day := 1 if hour >= 6 and hour < 19 else 0
	if day == _day:
		return
	_day = day
	_crossfade(_ambient, _pick(sound_ambient_day if day else sound_ambient_night))


## Rain, snow and wind loops for [param w] in [param month].
func set_weather(w: Weather, month: int) -> void:
	var snow := not sound_snow.is_empty() and Weather.winter(month) and w.rain > 0.1
	var precip: Array[AudioStream] = []
	if snow:
		precip = sound_snow
	elif w.rain >= 4.0:
		precip = sound_rain_heavy
	elif w.rain >= 0.1:
		precip = sound_rain_light
	_wet = not precip.is_empty()
	_crossfade(_precip, _pick(precip))
	var wind: Array[AudioStream] = []
	if w.wind_speed_m >= 8.0:
		wind = sound_wind_heavy
	elif w.wind_speed_m >= 2.0:
		wind = sound_wind_light
	_crossfade(_wind, _pick(wind))


## Fade from the playing one of [param pair] to [param stream]; null fades out.
func _crossfade(pair: Array[AudioStreamPlayer], stream: AudioStream) -> void:
	var from := pair[0] if pair[0].playing else pair[1]
	var to := pair[1] if from == pair[0] else pair[0]
	if from.playing and from.stream == stream:
		return
	var tween := create_tween().set_parallel()
	if stream:
		to.stream = stream
		to.volume_db = -80.0
		to.play()
		tween.tween_property(to, "volume_db", 0.0, crossfade_time)
	if from.playing:
		tween.tween_property(from, "volume_db", -80.0, crossfade_time)
		tween.chain().tween_callback(from.stop)


func _pick(list: Array[AudioStream]) -> AudioStream:
	return null if list.is_empty() else list.pick_random()


## Call [param play] again and again, a random [param lo] to [param hi] seconds apart.
func _repeat(lo: float, hi: float, play: Callable) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	add_child(timer)
	timer.timeout.connect(_on_repeat.bind(timer, lo, hi, play))
	timer.start(maxf(randf_range(lo, maxf(lo, hi)), 0.1))


func _on_repeat(timer: Timer, lo: float, hi: float, play: Callable) -> void:
	play.call()
	timer.start(maxf(randf_range(lo, maxf(lo, hi)), 0.1))


func _on_ambient_sfx() -> void:
	if enable_ambient_sfx and not ambient_sfx.is_empty():
		_sfx.stream = ambient_sfx.pick_random()
		_sfx.play()


func _on_thunder() -> void:
	if enable_thunder and _wet and not sound_thunder.is_empty():
		_thunder.stream = sound_thunder.pick_random()
		_thunder.play()


func _exit_tree() -> void:
	for player: AudioStreamPlayer in _ambient + _precip + _wind:
		player.stop()  # a loop still playing at quit keeps its stream alive
		player.stream = null

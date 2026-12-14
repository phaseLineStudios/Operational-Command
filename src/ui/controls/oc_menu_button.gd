@tool
class_name OCMenuButton
extends Button
## A menu button in the house style: film grain over it, a sound on hover and on click.

@export_group("UI Sounds")
@export var hover_sounds: Array[AudioStream] = [
	preload("res://audio/ui/sfx_ui_button_hover_01.wav"),
	preload("res://audio/ui/sfx_ui_button_hover_02.wav")
]
@export var hover_disabled_sounds: Array[AudioStream] = []
@export var click_sounds: Array[AudioStream] = [
	preload("res://audio/ui/sfx_ui_button_click_01.wav"),
]
@export var click_disabled_sounds: Array[AudioStream] = []

@export_group("Noise Overlay")
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "Enable/Disable noise overlay") var noise_enabled := true
@export_range(0.0, 1.0) var noise_opacity := 0.02
## Size of one grain in pixels.
@export var noise_grain := 1.0
@export var noise_seed := 0

var _sound := AudioStreamPlayer.new()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_sound.bus = &"UI"
	add_child(_sound)
	mouse_entered.connect(_play.bind(hover_sounds, hover_disabled_sounds, 0.02))
	pressed.connect(_play.bind(click_sounds, click_disabled_sounds, 0.1))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if noise_enabled:
		FilmGrain.draw(self, size, noise_seed, noise_opacity, noise_grain)


## A random sound of [param enabled_set] (or [param disabled_set] when disabled), its pitch up
## to [param pitch_spread] off.
func _play(
	enabled_set: Array[AudioStream], disabled_set: Array[AudioStream], pitch_spread: float
) -> void:
	var sounds := disabled_set if disabled else enabled_set
	if sounds.is_empty():
		return
	_sound.stream = sounds.pick_random()
	_sound.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	_sound.play()

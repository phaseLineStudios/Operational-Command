@tool
class_name OCMenuButton
extends Button
## A menu button in the house style: film grain over it, a sound on hover and on click.

## Put before the text while the button is pointed at or focused (a terminal's cursor); the
## text keeps its place otherwise. Empty for none.
@export var cursor := ""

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


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	mouse_entered.connect(
		func() -> void: Audio.play_ui(hover_disabled_sounds if disabled else hover_sounds, 0.02)
	)
	pressed.connect(func() -> void: Audio.play_ui(click_sounds, 0.1))
	if cursor != "":
		var base := text
		var pad := " ".repeat(cursor.length())
		var mark := func(on: bool) -> void: text = (cursor if on else pad) + base
		mark.call(false)
		mouse_entered.connect(mark.bind(true))
		mouse_exited.connect(func() -> void: mark.call(has_focus()))
		focus_entered.connect(mark.bind(true))
		focus_exited.connect(mark.bind(false))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if noise_enabled:
		FilmGrain.draw(self, size, noise_seed, noise_opacity, noise_grain)

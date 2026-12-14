class_name UiSounds
extends Resource
## Hover and click sounds of a house-style list or tab bar.

@export var hover: Array[AudioStream] = [
	preload("res://audio/ui/sfx_ui_button_hover_01.wav"),
	preload("res://audio/ui/sfx_ui_button_hover_02.wav")
]
@export var hover_disabled: Array[AudioStream] = []
@export var click: Array[AudioStream] = [preload("res://audio/ui/sfx_ui_button_click_01.wav")]
@export var click_disabled: Array[AudioStream] = []


## Play the hover sound for an item that is [param disabled] or not.
func play_hover(disabled: bool) -> void:
	Audio.play_ui(hover_disabled if disabled else hover, 0.02)


## Play the click sound for an item that is [param disabled] or not.
func play_click(disabled: bool) -> void:
	Audio.play_ui(click_disabled if disabled else click, 0.1)

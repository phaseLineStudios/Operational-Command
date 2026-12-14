class_name ReadOverlay
extends CanvasLayer
## A texture (the map, a document page) shown full screen to read. Esc, the close button, a
## right-click or a click beside it closes it, and the overlay frees itself.

@onready var _background: ColorRect = $Root/Background
@onready var _title: Label = %TitleLabel
@onready var _texture: TextureRect = %ViewportTexture


func _ready() -> void:
	(%CloseButton as Button).pressed.connect(queue_free)
	_background.gui_input.connect(_on_background_input)
	_texture.gui_input.connect(_on_texture_input)


## Show [param texture] under [param title].
func open_texture(texture: Texture2D, title: String = "") -> void:
	_title.text = title
	_texture.texture = texture


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()


func _on_texture_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		queue_free()


func _on_background_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		queue_free()

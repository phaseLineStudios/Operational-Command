extends Control
## The briefing board: the scenario's intel items pinned to the whiteboard at their board
## positions; clicking one opens it in a [ZoomViewer]. Continue goes to unit selection.

## Size of a pinned item on the board.
const PIN_SIZE := Vector2(170, 150)
## Widest a picture or document opens, as a share of the screen.
const VIEW_SHARE := 0.8
const PAPER := Color(0.93, 0.9, 0.8)
const INK := Color(0.12, 0.12, 0.12)

var _items: Array[IntelItem] = []

@onready var _layer: Control = $OCMenuContainer/Column/MarginContainer2/BoxContainer/ItemsLayer


func _ready() -> void:
	var s := Session.scenario
	var b := s.briefing
	(%Title as Label).text = b.title if b and b.title != "" else s.title
	var back: Button = %Back
	if Session.mode == Session.Mode.PLAYTEST:
		back.text = "Back to Editor"
	back.pressed.connect(Session.leave_mission)
	(%Continue as Button).pressed.connect(Session.goto.bind(Session.Screen.UNIT_SELECT))
	if b:
		_items = b.intel_items
		var board := Paths.texture(b.board_texture_path)
		if board:
			(%Whiteboard as TextureRect).texture = board
			(%Whiteboard as TextureRect).visible = true
	var placeholder: Label = $OCMenuContainer/Column/MarginContainer2/BoxContainer/Placeholder/Label
	placeholder.text = "No intelligence on the board."
	(placeholder.get_parent() as Control).visible = _items.is_empty()
	for item in _items:
		_layer.add_child(_pin(item))
	_layer.resized.connect(_place_pins)
	_place_pins()


## The page [param item] opens to, or null when its file is missing.
static func page_for(item: IntelItem, screen: Vector2) -> Control:
	if item.kind == IntelItem.Kind.IMAGE:
		var tex := Paths.texture(item.content_path)
		if tex == null:
			return null
		var rect := TextureRect.new()
		rect.texture = tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var fit := minf(
			screen.x * VIEW_SHARE / tex.get_width(), screen.y * VIEW_SHARE / tex.get_height()
		)
		rect.size = tex.get_size() * minf(fit, 1.0)
		return rect
	if not FileAccess.file_exists(item.content_path):
		return null
	var paper := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.set_content_margin_all(40)
	paper.add_theme_stylebox_override("panel", style)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.custom_minimum_size.x = minf(800.0, screen.x * VIEW_SHARE)
	text.add_theme_color_override("default_color", INK)
	var body := FileAccess.get_file_as_string(item.content_path).strip_edges()
	text.text = "[b]%s[/b]\n\n%s" % [item.title.to_upper(), body]
	paper.add_child(text)
	return paper


func _pin(item: IntelItem) -> Button:
	var pin := Button.new()
	pin.custom_minimum_size = PIN_SIZE
	pin.size = PIN_SIZE
	pin.text = item.title
	pin.clip_text = true
	pin.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	pin.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pin.expand_icon = true
	if item.kind == IntelItem.Kind.IMAGE:
		pin.icon = Paths.texture(item.content_path)
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.set_content_margin_all(8)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		pin.add_theme_stylebox_override(state, style)
	for state: String in [
		"font_color", "font_hover_color", "font_pressed_color", "font_focus_color"
	]:
		pin.add_theme_color_override(state, INK)
	pin.rotation_degrees = randf_range(-3.0, 3.0)
	pin.pressed.connect(_open.bind(item))
	return pin


func _place_pins() -> void:
	for i in _items.size():
		var pin: Control = _layer.get_child(i)
		pin.position = _items[i].board_position * _layer.size - PIN_SIZE / 2.0


func _open(item: IntelItem) -> void:
	var page := page_for(item, get_viewport_rect().size)
	if page == null:
		Log.warn("briefing", "intel item '%s' has no file '%s'" % [item.id, item.content_path])
		return
	add_child(ZoomViewer.new(page))

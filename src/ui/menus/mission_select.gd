extends Control
## The campaign map: a pin for each open mission (the next one to play in amber, those played
## dimmed), a line joining them in order, and a card to start the picked mission.

## Pin size in pixels.
@export var pin_size := Vector2i(28, 28)
@export var pin_sounds := UiSounds.new()
## Colour of the next mission's pin.
@export var next_color := Color(1.0, 0.722, 0.302)
## Colour of played missions' pins and of the route.
@export var done_color := Color(0.49, 1.0, 0.659)

var _scenarios: Array[ScenarioData] = []
var _pins: Dictionary[ScenarioData, Button] = {}
var _picked: ScenarioData
var _next: ScenarioData
var _hot: ScenarioData

@onready var _map: TextureRect = $Container/Map
@onready var _pins_layer: Control = $Container/PinsLayer
@onready var _catcher: Control = $Container/ClickCatcher
@onready var _card: Control = %MissionCard


func _ready() -> void:
	Audio.play_music(Audio.menu_music)
	($BackToCampaign as Button).pressed.connect(Session.goto.bind(Session.Screen.CAMPAIGN_SELECT))
	(%CardStartMission as Button).pressed.connect(
		func() -> void: Session.choose_scenario(_picked, Session.Mode.CAMPAIGN)
	)
	(%CardClose as Button).pressed.connect(_close_card)
	_catcher.gui_input.connect(_on_catcher_input)
	_pins_layer.draw.connect(_draw_route)
	_map.resized.connect(_place_pins)
	var c := Session.campaign
	if c == null or Session.save == null:
		return
	_map.texture = Paths.texture(c.scenario_bg_path)
	_scenarios = Content.campaign_scenarios(c)
	var open := CampaignProgress.unlocked(Session.save, _scenarios)
	for i in _scenarios.size():
		if open[i]:
			_pins[_scenarios[i]] = _make_pin(_scenarios[i])
	if open.has(true):
		_next = _scenarios[open.rfind(true)]
	(%Container as OCMenuContainer).caption = "THEATRE MAP // %s" % c.title.to_upper()
	_place_pins.call_deferred()


func _make_pin(s: ScenarioData) -> Button:
	var b := Button.new()
	b.flat = true
	b.tooltip_text = s.title
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(pin_size)
	for style: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		b.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	b.mouse_entered.connect(
		func() -> void:
			_hot = s
			_pins_layer.queue_redraw()
			pin_sounds.play_hover(false)
	)
	b.mouse_exited.connect(
		func() -> void:
			_hot = null
			_pins_layer.queue_redraw()
	)
	b.pressed.connect(_open_card.bind(s))
	_pins_layer.add_child(b)
	return b


## The map point of normalised [param p] on the letterboxed map image.
func _on_map(p: Vector2) -> Vector2:
	var tex := _map.texture
	if tex == null:
		return p * _map.size
	var scale := minf(_map.size.x / tex.get_width(), _map.size.y / tex.get_height())
	var drawn := tex.get_size() * scale
	return (_map.size - drawn) * 0.5 + p * drawn


func _place_pins() -> void:
	for s: ScenarioData in _pins:
		_pins[s].position = _on_map(s.map_position) - Vector2(pin_size) * 0.5
	_pins_layer.queue_redraw()


func _draw_route() -> void:
	var gap := pin_size.x * 0.5
	for i in range(1, _scenarios.size()):
		var a := _scenarios[i - 1]
		var b := _scenarios[i]
		if not (_pins.has(a) and _pins.has(b)):
			continue
		var from := _on_map(a.map_position)
		var to := _on_map(b.map_position)
		if from.distance_to(to) <= gap * 2.0:
			continue
		var dir := from.direction_to(to)
		var color := Color(done_color, 0.8 if Session.save.is_mission_completed(b.id) else 0.35)
		_pins_layer.draw_dashed_line(from + dir * gap, to - dir * gap, color, 1.5, 8.0)
	var font := get_theme_default_font()
	for s: ScenarioData in _pins:
		var at := _on_map(s.map_position)
		var color := next_color if s == _next else Color(done_color, 0.7)
		if s == _hot:
			color = Color.WHITE.lerp(color, 0.4)
		var r := pin_size.x * 0.5
		_pins_layer.draw_arc(at, r, 0.0, TAU, 32, color, 2.0, true)
		_pins_layer.draw_circle(at, 4.0, color)
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			_pins_layer.draw_line(at + d * (r + 3.0), at + d * (r + 9.0), color, 2.0)
		var label := s.title.to_upper()
		var plate := Vector2(at.x + r + 14.0, at.y - 11.0)
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_pins_layer.draw_rect(
			Rect2(plate, Vector2(w + 12.0, 22.0)), Color(0.008, 0.024, 0.016, 0.85)
		)
		_pins_layer.draw_rect(Rect2(plate, Vector2(w + 12.0, 22.0)), color, false, 1.0)
		_pins_layer.draw_string(font, plate + Vector2(6.0, 16.0), label, 0, -1, 15, color)


func _open_card(s: ScenarioData) -> void:
	pin_sounds.play_click(false)
	_picked = s
	(%CardTitle as Label).text = s.title
	(%CardImage as TextureRect).texture = Paths.texture(s.preview_path)
	(%CardDesc as RichTextLabel).text = s.description
	(%CardDifficulty as Label).text = (
		"DIFFICULTY: %s" % ScenarioData.Difficulty.find_key(s.difficulty)
	)
	_card.visible = true
	_catcher.visible = true


func _close_card() -> void:
	_card.visible = false
	_catcher.visible = false
	_picked = null


func _on_catcher_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and not _card.get_global_rect().has_point(mb.global_position):
		_close_card()

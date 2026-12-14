extends Control
## The campaign map: a pin for each open mission (the next one to play bright, those played
## dimmed), a line joining them in order, and a card to start the picked mission.

## Pin size in pixels.
@export var pin_size := Vector2i(24, 24)
@export var pin_sounds := UiSounds.new()

var _scenarios: Array[ScenarioData] = []
var _pins: Dictionary[ScenarioData, Button] = {}
var _picked: ScenarioData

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
			_pins[_scenarios[i]] = _make_pin(_scenarios[i], i == open.rfind(true))
	_place_pins.call_deferred()


func _make_pin(s: ScenarioData, next: bool) -> Button:
	var b := Button.new()
	b.text = "●"
	b.flat = true
	b.tooltip_text = s.title
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(pin_size)
	b.add_theme_font_size_override("font_size", pin_size.y)
	for style: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		b.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var dim := Color(1, 1, 1, 1.0 if next else 0.5)
	b.modulate = dim
	b.mouse_entered.connect(
		func() -> void:
			b.modulate = Color.WHITE
			pin_sounds.play_hover(false)
	)
	b.mouse_exited.connect(func() -> void: b.modulate = dim)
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
		_pins[s].position = _on_map(s.map_position) - Vector2(pin_size.x, pin_size.y * 1.6) * 0.5
	_pins_layer.queue_redraw()


func _draw_route() -> void:
	var gap := pin_size.x * 0.4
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
		var played := Session.save.is_mission_completed(b.id)
		var color := Color(1, 1, 1, 1.0 if played else 0.5)
		_pins_layer.draw_line(from + dir * gap, to - dir * gap, color, 1.0, true)


func _open_card(s: ScenarioData) -> void:
	pin_sounds.play_click(false)
	_picked = s
	(%CardTitle as Label).text = s.title
	(%CardImage as TextureRect).texture = Paths.texture(s.preview_path)
	(%CardDesc as RichTextLabel).text = s.description
	(%CardDifficulty as Label).text = (
		"Difficulty: %s" % ScenarioData.Difficulty.find_key(s.difficulty)
	)
	(%CardStartMission as Button).text = "Start Mission"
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

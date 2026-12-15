extends Control
## The campaign map: a radar blip for each open mission (the next one to play pings in amber,
## those played glow dim), a line joining them in order, and a card beside the picked blip to
## start it.

## Gap between a blip and its card, and the card's distance from the screen edge.
const CARD_GAP := Vector2(44, 24)
## Month names for the card's date.
const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]

## Pin size in pixels.
@export var pin_size := Vector2i(28, 28)
@export var pin_sounds := UiSounds.new()
## Colour of the next mission's pin.
@export var next_color := Color(1.0, 0.722, 0.302)
## Colour of played missions' pins and of the route.
@export var done_color := Color(0.8, 0.92, 1.0)
## Seconds per ping of the next mission's blip.
@export var period := 2.4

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
	_card.resized.connect(_pins_layer.queue_redraw)
	_card.minimum_size_changed.connect(_place_card)  # wrapped text settles a frame late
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


func _process(_delta: float) -> void:
	_pins_layer.queue_redraw()  # the next mission's ping


func _unhandled_input(event: InputEvent) -> void:
	if _card.visible and event.is_action_pressed(&"ui_cancel"):
		_close_card()
		get_viewport().set_input_as_handled()


## [param iso] ([code]1983-10-14T06:00:00[/code]) as a date and a 24-hour time:
## [code]["14 OCT 1983", "0600"][/code].
static func when(iso: String) -> PackedStringArray:
	var d := iso.get_slice("T", 0).split("-")
	var t := iso.get_slice("T", 1)
	if d.size() < 3 or not d[1].is_valid_int():
		return PackedStringArray(["-", "-"])
	var month := clampi(d[1].to_int(), 1, 12)
	var hhmm := t.get_slice(":", 0) + t.get_slice(":", 1) if t != "" else "-"
	return PackedStringArray(["%s %s %s" % [d[2], MONTHS[month - 1], d[0]], hhmm])


## A word for [param w] at mission start: fog first, then rain.
static func weather_text(w: Weather) -> String:
	if w == null:
		return "-"
	if w.fog_m < 1000.0:
		return "FOG"
	if w.rain >= 4.0:
		return "HEAVY RAIN"
	return "RAIN" if w.rain >= 0.1 else "CLEAR"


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
	if _card.visible:
		_place_card.call_deferred()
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
		var color := Color(done_color, 0.6 if Session.save.is_mission_completed(b.id) else 0.25)
		_pins_layer.draw_dashed_line(from + dir * gap, to - dir * gap, color, 1.5, 8.0)
	if _picked and _card.visible:
		_draw_leader(_on_map(_picked.map_position))
	var taken: Array[Rect2] = []
	for s: ScenarioData in _pins:
		taken.append(Rect2(_on_map(s.map_position) - Vector2(16, 16), Vector2(32, 32)))
	if _card.visible:
		taken.append(Rect2(_card.global_position - _pins_layer.global_position, _card.size))
	for s: ScenarioData in _pins:
		_draw_blip(s, taken)


## Draws the blip of [param s] and its label on the first corner whose label misses
## [param taken], which the label's box is then added to.
func _draw_blip(s: ScenarioData, taken: Array[Rect2]) -> void:
	var at := _on_map(s.map_position)
	var next := s == _next
	var color := next_color if next else done_color
	var lit := s == _hot or s == _picked
	if next:
		var t := fmod(Time.get_ticks_msec() / 1000.0, period) / period
		_pins_layer.draw_arc(at, 40.0 * t, 0.0, TAU, 48, Color(color, 1.0 - t), 1.5, true)
	_pins_layer.draw_circle(at, 10.0 if next else 7.0, Color(color, 0.18 if next else 0.1))
	_pins_layer.draw_circle(at, 4.0 if next else 3.0, color if next or lit else Color(color, 0.6))
	if lit:
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var corner := at + c * 14.0
			_pins_layer.draw_line(corner, corner - Vector2(c.x * 6.0, 0.0), color, 1.5)
			_pins_layer.draw_line(corner, corner - Vector2(0.0, c.y * 6.0), color, 1.5)
	var font := get_theme_default_font()
	var number := "%02d " % (_scenarios.find(s) + 1)
	var label := s.title.to_upper()
	var w_number := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var width := w_number + font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var side := Vector2(1, -1)
	var box := Rect2()
	for d: Vector2 in [Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner := at + d * 16.0
		box = Rect2(corner.x + 4.0 if d.x > 0 else corner.x - 4.0 - width, corner.y - 18, width, 18)
		side = d
		if not taken.any(func(r: Rect2) -> bool: return r.intersects(box)):
			break
	taken.append(box)
	_pins_layer.draw_rect(box.grow(3.0), Color(0.01, 0.014, 0.02, 0.75))  # masks the route
	var elbow := at + side * 16.0
	var line_color := Color(color, 0.9 if lit or next else 0.55)
	_pins_layer.draw_line(at + side * 6.0, elbow, line_color, 1.0, true)
	var x := box.position.x
	var tick := elbow.x + (4.0 if side.x > 0 else -4.0)
	_pins_layer.draw_line(elbow, Vector2(tick, elbow.y), line_color, 1.0)
	_pins_layer.draw_line(
		Vector2(x, elbow.y), Vector2(x + w_number - 4.0, elbow.y), line_color, 1.0
	)
	for part: Array in [[number, 13, Color(color, 0.6)], [label, 15, line_color]]:
		var text: String = part[0]
		var size: int = part[1]
		var tint: Color = part[2]
		_pins_layer.draw_string_outline(
			font, Vector2(x, elbow.y - 4.0), text, 0, -1, size, 4, Color(0.01, 0.014, 0.02, 0.9)
		)
		_pins_layer.draw_string(font, Vector2(x, elbow.y - 4.0), text, 0, -1, size, tint)
		x += font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## A line from the picked blip at [param at] to the near edge of its card.
func _draw_leader(at: Vector2) -> void:
	var card := Rect2(_card.global_position - _pins_layer.global_position, _card.size)
	var edge_x := card.position.x if card.position.x > at.x else card.end.x
	var end := Vector2(edge_x, clampf(at.y, card.position.y + 20.0, card.end.y - 20.0))
	var dir := at.direction_to(end)
	var color := next_color if _picked == _next else done_color
	_pins_layer.draw_line(at + dir * 16.0, end, Color(color, 0.8), 1.0, true)
	_pins_layer.draw_rect(Rect2(end - Vector2(3, 3), Vector2(6, 6)), color)


func _open_card(s: ScenarioData) -> void:
	pin_sounds.play_click(false)
	_picked = s
	var done := Session.save.is_mission_completed(s.id)
	var status := "COMPLETED" if done else ("NEXT OPERATION" if s == _next else "OPEN")
	(_card as OCMenuContainer).caption = "OBJ %02d // %s" % [_scenarios.find(s) + 1, status]
	(%CardTitle as Label).text = s.title.to_upper()
	(%CardImage as TextureRect).texture = Paths.texture(s.preview_path)
	(%CardDesc as RichTextLabel).text = s.description
	(%CardStartMission as Button).text = "> REPLAY MISSION" if done else "> COMMENCE MISSION"
	var date := when(s.start_time)
	var difficulty: String = ScenarioData.Difficulty.find_key(s.difficulty)
	var facts := %CardFacts as HBoxContainer
	for child in facts.get_children():
		child.queue_free()
	for fact: PackedStringArray in [
		PackedStringArray(["DATE", date[0]]),
		PackedStringArray(["H-HOUR", date[1]]),
		PackedStringArray(["WEATHER", weather_text(s.weather)]),
		PackedStringArray(["DIFFICULTY", difficulty]),
	]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override(&"separation", 0)
		var key := Label.new()
		key.text = fact[0]
		key.theme_type_variation = &"DimLabel"
		key.add_theme_font_size_override(&"font_size", 12)
		var value := Label.new()
		value.text = fact[1]
		box.add_child(key)
		box.add_child(value)
		facts.add_child(box)
	_card.visible = true
	_catcher.visible = true
	_place_card.call_deferred()


## Puts the card beside the picked blip: to its right, or to its left when it would run off
## screen, and kept inside the screen top to bottom.
func _place_card() -> void:
	if _picked == null or not _card.visible:
		return
	var at := (
		get_global_transform().affine_inverse()
		* (_pins_layer.get_global_transform() * _on_map(_picked.map_position))
	)
	_card.reset_size()
	var box := _card.size
	var x := at.x + CARD_GAP.x
	if x + box.x > size.x - CARD_GAP.y:
		x = at.x - CARD_GAP.x - box.x
	var y := clampf(at.y - box.y * 0.3, CARD_GAP.y, size.y - box.y - CARD_GAP.y)
	_card.position = Vector2(maxf(x, CARD_GAP.y), y)
	_pins_layer.queue_redraw()


func _close_card() -> void:
	_card.visible = false
	_catcher.visible = false
	_picked = null
	_pins_layer.queue_redraw()


func _on_catcher_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed:
		_close_card()

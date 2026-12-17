class_name PinBoard
extends AspectRatioContainer
## The campaign map with a pin per mission, dragged to where the mission sits (0–1 of the map).

## The author picked mission [param index].
signal picked(index: int)
## Pin [param index] was dragged to [param pos] (0–1 of the map).
signal moved(index: int, pos: Vector2)

const PIN_PX := 18.0
const PIN_COLOR := Color(0.85, 0.15, 0.1)
const SELECTED_COLOR := Color(1.0, 0.75, 0.1)

## The mission picked; -1 for none.
var selected := -1:
	set(v):
		selected = v
		_overlay.queue_redraw()
var _map := TextureRect.new()
var _overlay := Control.new()
var _pins: Array[Vector2] = []
var _titles: Array[String] = []
var _drag := -1


func _init() -> void:
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_SCALE
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_map)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_pins)
	add_child(_overlay)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Show [param map] (null: a plain board) with pins at [param pins] named [param titles].
func show_pins(map: Texture2D, pins: Array[Vector2], titles: Array[String]) -> void:
	_map.texture = map
	ratio = map.get_width() / float(map.get_height()) if map else 1.6
	_pins = pins
	_titles = titles
	_overlay.queue_redraw()


func _draw_pins() -> void:
	var area := Rect2(Vector2.ZERO, _overlay.size)
	if _map.texture == null:
		_overlay.draw_rect(area, Color(0.03, 0.036, 0.046))
	var font := get_theme_default_font()
	var taken: Array[Rect2] = []
	for i in _pins.size():
		if _pins[i].x < 0.0:
			continue
		var at := area.position + _pins[i] * area.size
		var color := SELECTED_COLOR if i == selected else PIN_COLOR
		_overlay.draw_circle(at, PIN_PX * 0.5, color)
		_overlay.draw_arc(at, PIN_PX * 0.5, 0, TAU, 24, Color.BLACK, 2)
		var text_at := at + Vector2(PIN_PX * 0.7, 5)
		var box := Rect2(text_at - Vector2(0, 14), font.get_string_size(_titles[i], 0, -1, 16))
		# close pins: step the label down past the others
		while taken.any(func(r: Rect2) -> bool: return r.intersects(box)):
			box.position.y += box.size.y
		taken.append(box)
		text_at.y = box.position.y + 14
		var left := HORIZONTAL_ALIGNMENT_LEFT
		_overlay.draw_string_outline(font, text_at, _titles[i], left, -1, 16, 4, Color.BLACK)
		_overlay.draw_string(font, text_at, _titles[i], left, -1, 16, Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	var area := _overlay.get_rect()
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_drag = _pin_at(mb.position, area)
			if _drag >= 0:
				selected = _drag
				picked.emit(_drag)
		elif _drag >= 0:
			moved.emit(_drag, _pins[_drag])
			_drag = -1
		_overlay.queue_redraw()
		accept_event()
	elif motion and _drag >= 0 and area.size.x > 0:
		var p := ((motion.position - area.position) / area.size).clamp(Vector2.ZERO, Vector2.ONE)
		_pins[_drag] = p
		_overlay.queue_redraw()
		accept_event()


func _pin_at(pos: Vector2, area: Rect2) -> int:
	for i in range(_pins.size() - 1, -1, -1):
		if (area.position + _pins[i] * area.size).distance_to(pos) <= PIN_PX:
			return i
	return -1

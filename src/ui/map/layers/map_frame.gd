class_name MapFrame
extends MapLayer
## The sheet around the terrain: margin, title, map details, grid numbers along
## every edge, and the terrain's background and border. Drawn in map pixels, not
## terrain metres; [member terrain_rect] says where the terrain sits.

## Margin (sheet) colour.
@export var margin_color: Color = Color.WHITE
## Terrain background colour.
@export var base_color: Color = Color(0.993332, 0.99162, 0.98202)
## Border colour around the terrain.
@export var border_color: Color = Color(0.27451, 0.219608, 0.219608)
## Border width in px, drawn outside the terrain.
@export var border_px: float = 2.0
## Colour of all margin text.
@export var text_color: Color = Color(0.27451, 0.219608, 0.219608)

## Where the terrain sits in this control, set by the map.
var terrain_rect := Rect2()
## Title font size; details are 3/4 of it.
var title_size: int = 24
## Grid number font size.
var label_size: int = 14


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), margin_color)
	var font := get_theme_default_font()
	if model == null:
		draw_string(
			font,
			Vector2(0, size.y * 0.5),
			"NO TERRAIN DATA",
			HORIZONTAL_ALIGNMENT_CENTER,
			size.x,
			37,
			Color.BLACK
		)
		return
	draw_rect(terrain_rect.grow(border_px * 0.5), border_color, false, border_px)
	draw_rect(terrain_rect, base_color)
	_draw_header(font)
	_draw_grid_numbers(font)


# Title centred, country and scale on the left, sheet / series / edition on the right.
func _draw_header(font: Font) -> void:
	var t := model.data
	var r := terrain_rect
	var label_top := r.position.y - 2.0 * font.get_ascent(label_size) - 1.0
	if t.name != "":
		var y := (label_top + font.get_ascent(title_size)) * 0.5
		_text(font, t.name, Vector2(r.get_center().x, y), title_size, true, 0.5)
	var detail := int(title_size * 0.75)
	var y := (label_top + font.get_ascent(detail)) * 0.5
	var left: PackedStringArray = []
	if t.country != "":
		left.append(t.country.to_upper())
	if t.map_scale != "":
		left.append("SCALE " + t.map_scale)
	if not left.is_empty():
		_text(font, "  ".join(left), Vector2(r.position.x, y), detail, true)
	# Right-aligned run: small raised captions before bold values.
	var parts: Array = []
	for pair: Array in [["SHEET ", t.sheet], ["SERIES ", t.series], ["EDITION ", t.edition]]:
		var value: String = pair[1]
		if value == "":
			continue
		if not parts.is_empty():
			parts.append(["  ", detail, 0.0, false])
		parts.append([pair[0], int(detail * 0.6), -detail * 0.3, false])
		parts.append([value, detail, 0.0, true])
	var x := r.end.x
	for i in range(parts.size() - 1, -1, -1):
		var part: Array = parts[i]
		var text: String = part[0]
		var fs: int = part[1]
		var lift: float = part[2]
		var bold: bool = part[3]
		x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_text(font, text, Vector2(x, y + lift), fs, bold)


# Grid square numbers on all four edges; every tenth is larger and bold.
func _draw_grid_numbers(font: Font) -> void:
	var r := terrain_rect
	var ascent := font.get_ascent(label_size)
	var descent := font.get_height(label_size) - ascent
	var start := Vector2i(model.data.grid_start_x, model.data.grid_start_y)
	for axis in 2:
		var i := 0
		while i * MapGrid.SQUARE_M < r.size[axis]:
			var n := start[axis] + i
			var tenth := n % 10 == 0
			var fs := int(label_size * 1.15) if tenth else label_size
			var extra := 5.0 if tenth else 0.0
			var at := r.position[axis] + i * MapGrid.SQUARE_M
			if axis == 0:
				var top := Vector2(at, r.position.y - ascent - 1.0 - extra)
				var bottom := Vector2(at, r.end.y + ascent + 10.0 + extra)
				_text(font, str(n), top, fs, tenth, 0.5)
				_text(font, str(n), bottom, fs, tenth, 0.5)
			else:
				var y := at + descent
				_text(font, str(n), Vector2(r.position.x - 10.0 - extra, y), fs, tenth, 1.0)
				_text(font, str(n), Vector2(r.end.x + 10.0 + extra, y), fs, tenth)
			i += 1


# Text with its baseline at [param pos]; [param anchor] 0 = left, 0.5 = centre, 1 = right.
func _text(
	font: Font, text: String, pos: Vector2, fs: int, bold: bool, anchor: float = 0.0
) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := pos - Vector2(w * anchor, 0.0)
	# Faux bold: the same text three times, a fraction of a pixel apart.
	for dx: float in [0.0, 0.6, 1.2] if bold else [0.0]:
		draw_string(font, at + Vector2(dx, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_color)

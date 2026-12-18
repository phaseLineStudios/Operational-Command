class_name MapFrame
extends MapLayer
## The sheet around the terrain: margin, title, map details, grid numbers along every edge (the
## leading digit small, as on military sheets), the corners' geographic coordinates, and the
## terrain's background and border. Drawn in map pixels, not terrain metres;
## [member terrain_rect] says where the terrain sits.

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
## The sheet's true printed scale (1 : this), set by whoever prints it; 0 prints the terrain's
## own [member TerrainData.map_scale].
var print_scale: float = 0.0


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
	_draw_corners(font)


## The printed scale as text: "1:3,550" (to the nearest 50), or the terrain's own.
func scale_text() -> String:
	if print_scale <= 0.0:
		return model.data.map_scale if model else ""
	var n := roundi(print_scale / 50.0) * 50
	var digits := str(n)
	var grouped := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			grouped += ","
		grouped += digits[i]
	return "1:" + grouped


## [param degrees] as degrees, minutes and seconds with [param hemisphere] ("N", "E" ...).
static func dms(degrees: float, hemisphere: String) -> String:
	var total := roundi(absf(degrees) * 3600.0)
	@warning_ignore("integer_division")
	var d := total / 3600
	@warning_ignore("integer_division")
	var m := (total % 3600) / 60
	return "%d°%02d'%02d\"%s" % [d, m, total % 60, hemisphere]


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
	var scale := scale_text()
	if scale != "":
		left.append(scale)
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


# Grid numbers on all four edges, military style: the leading digit small, the two after it
# large (all three are read in a grid reference).
func _draw_grid_numbers(font: Font) -> void:
	var r := terrain_rect
	var ascent := font.get_ascent(label_size)
	var descent := font.get_height(label_size) - ascent
	var start := Vector2i(model.data.grid_start_x, model.data.grid_start_y)
	# across: a number's width plus a gap; down: a line of text. Large sheets number fewer lines.
	var room := Vector2(
		font.get_string_size("000", HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x * 1.4,
		font.get_height(label_size) * 1.3
	)
	for axis in 2:
		var every := number_step(room[axis])
		var i := 0
		while i * MapGrid.SQUARE_M < r.size[axis]:
			if posmod(start[axis] + i, every) != 0:
				i += 1
				continue
			var n := "%03d" % posmod(start[axis] + i, 1000)  # 999 -> 000: the next 100 km square
			var at := r.position[axis] + i * MapGrid.SQUARE_M
			if axis == 0:
				_number(font, n, Vector2(at, r.position.y - descent - 3.0), 0.5)
				_number(font, n, Vector2(at, r.end.y + ascent + 4.0), 0.5)
			else:
				var y := at + ascent * 0.4
				_number(font, n, Vector2(r.position.x - 8.0, y), 1.0)
				_number(font, n, Vector2(r.end.x + 8.0, y), 0.0)
			i += 1


## Number every this many grid lines (1, 2, 5 or 10) so numbers [param room] map px wide fit
## between them; multiples of it are numbered, so kilometre lines always are.
static func number_step(room: float) -> int:
	for every: int in [1, 2, 5]:
		if every * MapGrid.SQUARE_M >= room:
			return every
	return 10


# A grid number [param n] (three digits) with its baseline at [param pos]: the first digit small
# and raised, the rest large; [param anchor] 0 = left, 0.5 = centre, 1 = right.
func _number(font: Font, n: String, pos: Vector2, anchor: float) -> void:
	var small := int(label_size * 0.65)
	var lead := n.substr(0, 1)
	var rest := n.substr(1)
	var w_lead := font.get_string_size(lead, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
	var w_rest := font.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
	var x := pos.x - (w_lead + w_rest) * anchor
	_text(font, lead, Vector2(x, pos.y - label_size * 0.35), small, false)
	_text(font, rest, Vector2(x + w_lead, pos.y), label_size, false)


# Each corner's latitude (beside it) and longitude (above or below it).
func _draw_corners(font: Font) -> void:
	var t := model.data
	var r := terrain_rect
	var fs := int(label_size * 0.7)
	var lat_bottom := t.latitude - t.height_m / 111320.0
	var lon_right := t.longitude + t.width_m / (111320.0 * cos(deg_to_rad(t.latitude)))
	for corner: Array in [
		[r.position, t.latitude, t.longitude, -1.0, -1.0],
		[Vector2(r.end.x, r.position.y), t.latitude, lon_right, 1.0, -1.0],
		[Vector2(r.position.x, r.end.y), lat_bottom, t.longitude, -1.0, 1.0],
		[r.end, lat_bottom, lon_right, 1.0, 1.0],
	]:
		var at: Vector2 = corner[0]
		var lat_deg: float = corner[1]
		var lon_deg: float = corner[2]
		var lat := dms(lat_deg, "N")
		var lon := dms(lon_deg, "E")
		var sx: float = corner[3]
		var sy: float = corner[4]
		# outside the grid numbers: latitude nearer the map, longitude beyond it
		var near: float = font.get_height(label_size) + 6.0 + (float(fs) if sy > 0.0 else 0.0)
		var align := 1.0 if sx < 0.0 else 0.0
		var x := at.x - sx * 2.0
		_text(font, lat, Vector2(x, at.y + sy * near), fs, false, align)
		_text(font, lon, Vector2(x, at.y + sy * (near + fs * 1.1)), fs, false, align)


# Text with its baseline at [param pos]; [param anchor] 0 = left, 0.5 = centre, 1 = right.
func _text(
	font: Font, text: String, pos: Vector2, fs: int, bold: bool, anchor: float = 0.0
) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := pos - Vector2(w * anchor, 0.0)
	# Faux bold: the same text three times, a fraction of a pixel apart.
	for dx: float in [0.0, 0.6, 1.2] if bold else [0.0]:
		draw_string(font, at + Vector2(dx, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_color)

class_name ContourLayer
extends MapLayer
## Contour lines from the height map: thin lines every contour interval, and every
## [member index_every]th one an index contour, heavier and labelled with its elevation.

## Colour of ordinary contours.
@export var line_color: Color = Color(0.66, 0.45, 0.28)
## Colour of index contours.
@export var thick_color: Color = Color(0.58, 0.36, 0.2)
## Width of ordinary contours in px; heavy ones are 1.6 times wider.
@export var line_px: float = 1.0
## Every this many contours is an index contour (counted from elevation 0).
@export var index_every: int = 5
## Distance between labels along a line, in metres.
@export var label_every_m: float = 400.0
## Label text colour.
@export var label_color: Color = Color(0.58, 0.36, 0.2)
## Label font size; the map sets it from the map size.
@export var label_size: int = 12
## Space left between the line and each end of a label, in px.
@export var label_gap_px: float = 8.0

var _contours: Dictionary[int, Array] = {}


func _rebuild() -> void:
	_contours.clear()
	if model:
		_contours = Contours.build(model.data)


func _draw() -> void:
	var font := get_theme_default_font()
	var index_m := index_every * maxi(1, model.data.contour_interval_m) if model else 0
	for elev in _contours:
		var thick := index_m > 0 and elev % index_m == 0
		var color := thick_color if thick else line_color
		var width := maxf(0.5, line_px * (1.6 if thick else 1.0))
		var text := str(elev)
		var half_gap := (
			font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x * 0.5
		)
		half_gap += label_gap_px
		for line: PackedVector2Array in _contours[elev]:
			var cum := _distances(line)
			var from := 0.0
			if thick and label_every_m > 0.0:
				var at := label_every_m
				while at <= cum[cum.size() - 1]:
					_draw_slice(line, cum, from, at - half_gap, color, width)
					_draw_label(line, cum, at, text, font)
					from = at + half_gap
					at += label_every_m
			_draw_slice(line, cum, from, cum[cum.size() - 1], color, width)


# Distance along [param line] at each of its points.
static func _distances(line: PackedVector2Array) -> PackedFloat32Array:
	var cum := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		cum.append(cum[i - 1] + line[i - 1].distance_to(line[i]))
	return cum


# The point [param s] metres along [param line].
static func _point_at(line: PackedVector2Array, cum: PackedFloat32Array, s: float) -> Vector2:
	var i := clampi(cum.bsearch(s), 1, line.size() - 1)
	var seg := cum[i] - cum[i - 1]
	return (
		line[i] if seg <= 0.0 else line[i - 1].lerp(line[i], clampf((s - cum[i - 1]) / seg, 0, 1))
	)


# The stretch of [param line] between distances [param a] and [param b].
func _draw_slice(
	line: PackedVector2Array,
	cum: PackedFloat32Array,
	a: float,
	b: float,
	color: Color,
	width: float
) -> void:
	if b <= a:
		return
	var run := PackedVector2Array([_point_at(line, cum, a)])
	for i in line.size():
		if cum[i] > a and cum[i] < b:
			run.append(line[i])
	run.append(_point_at(line, cum, b))
	draw_polyline(run, color, width, true)


func _draw_label(
	line: PackedVector2Array, cum: PackedFloat32Array, at: float, text: String, font: Font
) -> void:
	var dir := _point_at(line, cum, at + 1.0) - _point_at(line, cum, at - 1.0)
	var angle := dir.angle()
	if absf(angle) > PI * 0.5:
		angle += PI  # keep text upright
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size)
	draw_set_transform(_point_at(line, cum, at), angle)
	draw_string(
		font,
		Vector2(-size.x * 0.5, font.get_ascent(label_size) - size.y * 0.5),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		label_size,
		label_color
	)
	draw_set_transform(Vector2.ZERO)

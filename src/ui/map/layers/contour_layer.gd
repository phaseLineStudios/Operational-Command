class_name ContourLayer
extends MapLayer
## Contour lines from the height map: thin lines every contour interval, and every
## [member index_every]th one an index contour, heavier and labelled with its elevation. A closed
## contour around a hollow is a depression contour, ticked on its downhill side.

## Colour of ordinary contours.
@export var line_color: Color = Color(0.63, 0.4, 0.37)
## Colour of index contours.
@export var thick_color: Color = Color(0.53, 0.3, 0.28)
## Width of ordinary contours in px; heavy ones are 1.6 times wider.
@export var line_px: float = 1.4
## Every this many contours is an index contour (counted from elevation 0).
@export var index_every: int = 5
## Distance between labels along a line, in metres; the map sets it from the map size.
@export var label_every_m: float = 400.0
## Label text colour.
@export var label_color: Color = Color(0.53, 0.3, 0.28)
## Label font size; the map sets it from the map size.
@export var label_size: int = 12
## Space left between the line and each end of a label, in px.
@export var label_gap_px: float = 8.0
## Distance between the ticks of a depression contour, in px.
@export var tick_spacing_px: float = 12.0
## Length of a depression contour's ticks, in px.
@export var tick_length_px: float = 3.0

var _contours: Dictionary[int, Array] = {}
# Depression ticks as start, end pairs.
var _ticks := PackedVector2Array()


func _rebuild() -> void:
	_contours.clear()
	_ticks.clear()
	if model:
		_contours = Contours.build(model.data)
		for elev in _contours:
			for line: PackedVector2Array in _contours[elev]:
				_ticks.append_array(depression_ticks(line, model, tick_spacing_px, tick_length_px))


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
	if not _ticks.is_empty():
		draw_multiline(_ticks, line_color, maxf(0.5, line_px), true)


## Ticks on the inside of [param line] when it closes around ground lower than just outside it
## (a hollow), every [param spacing] px and [param length] px long, as start, end pairs; none
## for an open line or a hill.
static func depression_ticks(
	line: PackedVector2Array, terrain: TerrainModel, spacing: float, length: float
) -> PackedVector2Array:
	var out := PackedVector2Array()
	if line.size() < 4 or line[0].distance_to(line[line.size() - 1]) > 0.01 or spacing <= 0.0:
		return out
	var probe := maxf(terrain.data.elevation_resolution_m, 4.0)
	var a := line[0]
	var normal := (line[1] - a).normalized().orthogonal()
	var mid := (a + line[1]) * 0.5
	if not Geometry2D.is_point_in_polygon(mid + normal * 0.5, line):
		normal = -normal  # point it inside
	var inside := terrain.elevation_m_at(mid + normal * probe)
	if inside >= terrain.elevation_m_at(mid - normal * probe):
		return out
	var cum := _distances(line)
	var s := spacing * 0.5
	while s < cum[cum.size() - 1]:
		var p := _point_at(line, cum, s)
		var q := _point_at(line, cum, minf(s + 1.0, cum[cum.size() - 1]))
		var n := (q - p).normalized().orthogonal()
		if not Geometry2D.is_point_in_polygon(p + n * 0.5, line):
			n = -n
		out.append_array([p, p + n * length])
		s += spacing
	return out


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
	draw_halo_text(
		self,
		font,
		Vector2(-size.x * 0.5, font.get_ascent(label_size) - size.y * 0.5),
		text,
		label_size,
		label_color
	)
	draw_set_transform(Vector2.ZERO)

class_name MinefieldLayer
extends MapLayer
## Minefields as on a staff map: a dashed outline with triangles pointing inward and "MINE"
## written inside, blue for the viewer's own fields and red for the enemy's.

## Outline width and dash pattern, in map pixels.
@export var line_width: float = 3.0
@export var dash_px: float = 12.0
@export var gap_px: float = 8.0
## Triangles around the outline, and their size.
@export var triangles: int = 8
@export var triangle_px: float = 12.0
@export var label_size: int = 18
@export var own_color := Color(0.1, 0.25, 0.75)
@export var enemy_color := Color(0.8, 0.1, 0.1)

var _fields: Array[SimZone] = []
var _side: Stance.Side = Stance.Side.FRIEND


## Show [param fields] as seen by [param side] (own fields blue, the others red).
func show_minefields(fields: Array[SimZone], side: Stance.Side) -> void:
	_fields = fields
	_side = side
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	for z in _fields:
		var color := own_color if z.side == _side else enemy_color
		var r := z.radius_m
		var dashes := maxi(4, roundi(TAU * r / (dash_px + gap_px)))
		var step := TAU / dashes
		var dash := step * dash_px / (dash_px + gap_px)
		for i in dashes:
			draw_arc(z.centre_m, r, i * step, i * step + dash, 6, color, line_width, true)
		for i in triangles:
			var dir := Vector2.from_angle(TAU * (i + 0.5) / triangles)
			var side := dir.orthogonal() * triangle_px * 0.5
			var base := z.centre_m + dir * r
			draw_colored_polygon(
				PackedVector2Array([base - side, base + side, base - dir * triangle_px]), color
			)
		var w := font.get_string_size("MINE", HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
		var at := z.centre_m + Vector2(-w * 0.5, font.get_ascent(label_size) * 0.5)
		draw_string(font, at, "MINE", HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, color)

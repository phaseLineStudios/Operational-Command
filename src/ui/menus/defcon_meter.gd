class_name DefconMeter
extends Control
## The readiness level as a row of five cells, DEFCON 5 (peace) to 1 (war); the current one lit.

## The readiness level, 1 to 5.
@export_range(1, 5) var level := 4:
	set(v):
		level = v
		queue_redraw()
@export var color := Color(0.8, 0.92, 1.0)
## The lit cell's colour at DEFCON 2 and 1.
@export var danger_color := Color(1.0, 0.16, 0.12)


func _ready() -> void:
	custom_minimum_size = Vector2(0, 44)


func _draw() -> void:
	var font := get_theme_font(&"font", &"Label")
	var gap := 6.0
	var w := (size.x - gap * 4.0) / 5.0
	for i in 5:
		var n := 5 - i
		var r := Rect2(i * (w + gap), 0.0, w, size.y)
		var lit := n == level
		var col := danger_color if lit and n <= 2 else color
		if lit:
			draw_rect(r, col)
		else:
			draw_rect(r, Color(col, 0.35), false, 1.0)
		var text := str(n)
		var text_col := Color(0.02, 0.03, 0.04) if lit else Color(col, 0.5)
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		draw_string(
			font,
			r.get_center() + Vector2(-ts.x / 2.0, ts.y / 3.0),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			18,
			text_col
		)

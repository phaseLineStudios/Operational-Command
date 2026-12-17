class_name GridLayer
extends MapLayer
## The grid: fine black lines every 100 m (the squares grid references name), every tenth line
## a touch heavier, drawn as lines so they stay sharp at any resolution.

## Colour of the grid lines.
@export var line_color: Color = Color(0.1, 0.09, 0.09, 0.85)
## Width of a grid line in map px (metres).
@export var line_px: float = 0.8
## Width of every tenth line.
@export var tenth_line_px: float = 1.3


func _rebuild() -> void:
	queue_redraw()


func _draw() -> void:
	if model == null:
		return
	var size_m := model.size_m()
	var start := Vector2i(model.data.grid_start_x, model.data.grid_start_y)
	for axis in 2:
		var i := 0
		while i * MapGrid.SQUARE_M <= size_m[axis] + 0.01:
			var at := minf(i * MapGrid.SQUARE_M, size_m[axis])
			var tenth := (start[axis] + i) % 10 == 0
			var w := tenth_line_px if tenth else line_px
			var a := Vector2(at, 0.0) if axis == 0 else Vector2(0.0, at)
			var b := Vector2(at, size_m.y) if axis == 0 else Vector2(size_m.x, at)
			draw_line(a, b, line_color, w, true)
			i += 1

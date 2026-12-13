class_name PathGridOverlay
extends MapLayer
## Debug view of a [PathGrid]: blocked cells red, passable cells shaded by cost.

## Opacity of the cell colours.
@export_range(0.0, 1.0, 0.05) var alpha: float = 0.75
## Cost shown as full red.
@export var max_cost: float = 5.0

## The grid shown; null hides the overlay.
var grid: PathGrid:
	set(v):
		grid = v
		queue_redraw()


func _draw() -> void:
	if grid == null:
		return
	var red := Color(0.9, 0.2, 0.2, alpha)
	var half := Vector2.ONE * PathGrid.CELL_M * 0.5
	for y in grid.rows:
		for x in grid.cols:
			var centre := grid.cell_center_m(Vector2i(x, y))
			var color := red
			if not grid.is_blocked(centre):
				var t := clampf(grid.cost_at(centre) / maxf(0.001, max_cost), 0.0, 1.0)
				color = Color(t, t, 0.0, alpha).lerp(Color(1, 0, 0, alpha), t)
			draw_rect(Rect2(centre - half, half * 2.0), color)

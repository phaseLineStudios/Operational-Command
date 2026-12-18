class_name MapLayer
extends Control
## One drawing layer of a [TerrainMap], in terrain metres (1 px = 1 m).
##
## Layers cache what is expensive to work out; [method refresh] drops the cache
## after the terrain changed and redraws.

## Paper colour of the halo around map text.
const HALO_COLOR := Color(0.99, 0.985, 0.97)
## Halo width as a share of the text size: wide enough to part text from what lies under it.
const HALO := 0.28

## The map being drawn; null draws nothing.
var model: TerrainModel:
	set(v):
		model = v
		refresh()


## Draw [param text] on [param item] with its left baseline at [param at], in a paper halo.
static func draw_halo_text(
	item: CanvasItem, font: Font, at: Vector2, text: String, size: int, color: Color
) -> void:
	var halo := maxi(2, roundi(size * HALO))
	item.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, halo, HALO_COLOR)
	item.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Rebuild cached geometry and redraw.
func refresh() -> void:
	_rebuild()
	queue_redraw()


## Override: rebuild cached geometry from [member model] (may be null).
func _rebuild() -> void:
	pass

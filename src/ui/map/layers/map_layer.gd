class_name MapLayer
extends Control
## One drawing layer of a [TerrainMap], in terrain metres (1 px = 1 m).
##
## Layers cache what is expensive to work out; [method refresh] drops the cache
## after the terrain changed and redraws.

## The map being drawn; null draws nothing.
var model: TerrainModel:
	set(v):
		model = v
		refresh()


## Rebuild cached geometry and redraw.
func refresh() -> void:
	_rebuild()
	queue_redraw()


## Override: rebuild cached geometry from [member model] (may be null).
func _rebuild() -> void:
	pass

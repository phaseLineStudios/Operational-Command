class_name Navigation
extends RefCounted
## Path grids for one map, built on first use per mobility profile and road preference.

## Emitted after [method invalidate]; holders of old grids should re-plan.
signal changed

## The map the grids are built from.
var model: TerrainModel

var _grids: Dictionary[String, PathGrid] = {}


func _init(p_model: TerrainModel) -> void:
	model = p_model


## The grid for [param profile] and [param route].
func grid(profile: Mobility.Profile, route := PathGrid.Route.ROADS) -> PathGrid:
	var key := "%d:%d" % [profile, route]
	if not _grids.has(key):
		_grids[key] = PathGrid.new(model, profile, route)
	return _grids[key]


## Path in metres for [param profile]; empty when unreachable.
func find_path_m(
	profile: Mobility.Profile, from_m: Vector2, to_m: Vector2, route := PathGrid.Route.ROADS
) -> PackedVector2Array:
	return grid(profile, route).find_path_m(from_m, to_m)


## Drop every grid after the terrain changed (bridge built or blown, map edited).
func invalidate() -> void:
	model.refresh()
	_grids.clear()
	changed.emit()

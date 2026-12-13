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


## The grid for [param profile] with roads weighted by [param road_weight] (0–1).
func grid(profile: Mobility.Profile, road_weight: float = 1.0) -> PathGrid:
	var key := "%d:%.2f" % [profile, clampf(road_weight, 0.0, 1.0)]
	if not _grids.has(key):
		_grids[key] = PathGrid.new(model, profile, road_weight)
	return _grids[key]


## Path in metres for [param profile]; empty when unreachable.
func find_path_m(
	profile: Mobility.Profile, from_m: Vector2, to_m: Vector2, road_weight: float = 1.0
) -> PackedVector2Array:
	return grid(profile, road_weight).find_path_m(from_m, to_m)


## Drop every grid after the terrain changed (bridge built or blown, map edited).
func invalidate() -> void:
	model.refresh()
	_grids.clear()
	changed.emit()

class_name Navigation
extends RefCounted
## Path grids for one map, built on first use per mobility profile and road preference.

## Emitted after [method invalidate]; holders of old grids should re-plan.
signal changed

## The map the grids are built from.
var model: TerrainModel

var _grids: Dictionary[String, PathGrid] = {}
# What lies in each cell, shared by every grid; null until a grid is needed.
var _survey: TerrainSurvey


func _init(p_model: TerrainModel) -> void:
	model = p_model


## The grid for [param profile] and [param route].
func grid(profile: Mobility.Profile, route := PathGrid.Route.ROADS) -> PathGrid:
	var key := "%d:%d" % [profile, route]
	if not _grids.has(key):
		_grids[key] = PathGrid.new(model, profile, route, survey())
	return _grids[key]


## What lies in each path grid cell (shared by every grid of this map, built on first use).
func survey() -> TerrainSurvey:
	if _survey == null:
		_survey = TerrainSurvey.new(model, PathGrid.CELL_M, PathGrid.LINE_RADIUS_M)
	return _survey


## Path in metres for [param profile]; empty when unreachable.
func find_path_m(
	profile: Mobility.Profile, from_m: Vector2, to_m: Vector2, route := PathGrid.Route.ROADS
) -> PackedVector2Array:
	return grid(profile, route).find_path_m(from_m, to_m)


## Drop every grid after the terrain changed (bridge built or blown, map edited).
func invalidate() -> void:
	model.refresh()
	_grids.clear()
	_survey = null
	changed.emit()

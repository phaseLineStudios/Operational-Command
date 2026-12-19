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


## Drop every grid after the terrain changed (map edited); with [param area_m], only lines
## changed and only there (a bridge built or blown): the grids are patched in that area, as
## rebuilding them all at once stalls the game.
func invalidate(area_m := Rect2()) -> void:
	model.refresh()
	if area_m.has_area() and _survey != null:
		_survey.resurvey_lines(model, PathGrid.LINE_RADIUS_M)
		for g: PathGrid in _grids.values():
			g.repaint(model, _survey, area_m)
	else:
		_grids.clear()
		_survey = null
	changed.emit()

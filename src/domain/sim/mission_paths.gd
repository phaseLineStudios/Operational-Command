class_name MissionPaths
extends RefCounted
## Paths for the units of one mission: the map's grids, plus a side's own minefields, which
## its units route around.

## Extra cost of cells inside an own minefield.
const MINEFIELD_COST := 25.0

var _world: SimWorld
var _grids: Dictionary[String, PathGrid] = {}


func _init(world: SimWorld) -> void:
	_world = world


## The grid [param u] should plan on with roads weighted by [param road_weight].
func grid_for(u: SimUnit, road_weight: float) -> PathGrid:
	var fields := _world.zones_of(SimZone.Kind.MINEFIELD).filter(
		func(z: SimZone) -> bool: return z.side == u.side
	)
	var profile := u.template.mobility
	if fields.is_empty():
		return _world.navigation.grid(profile, road_weight)
	var key := "%d:%d:%.2f" % [u.side, profile, clampf(road_weight, 0.0, 1.0)]
	if not _grids.has(key):
		var g := PathGrid.new(_world.terrain, profile, road_weight)
		for z: SimZone in fields:
			g.scale_cost_in_circle(z.centre_m, z.radius_m, MINEFIELD_COST)
		_grids[key] = g
	return _grids[key]


## Drop the minefield-aware grids (a minefield was laid or the map changed).
func invalidate() -> void:
	_grids.clear()

class_name MissionPaths
extends RefCounted
## Paths for the units of one mission: the map's grids, plus the minefields a side knows of
## (its own and those it spotted), which its units route around.

## Extra cost of cells inside a known minefield.
const MINEFIELD_COST := 25.0

# Weak: the world owns this object, and a strong link back would keep both alive forever.
var _world_ref: WeakRef
var _world: SimWorld:
	get:
		return _world_ref.get_ref() as SimWorld
var _grids: Dictionary[String, PathGrid] = {}


func _init(world: SimWorld) -> void:
	_world_ref = weakref(world)


## The grid [param u] should plan a [param route] on.
func grid_for(u: SimUnit, route: PathGrid.Route) -> PathGrid:
	var fields := _world.zones_of(SimZone.Kind.MINEFIELD).filter(
		func(z: SimZone) -> bool: return z.known_to(u.side)
	)
	var profile := u.template.mobility
	if fields.is_empty():
		return _world.navigation.grid(profile, route)
	var key := "%d:%d:%d" % [u.side, profile, route]
	if not _grids.has(key):
		var g := PathGrid.new(_world.terrain, profile, route, _world.navigation.survey())
		for z: SimZone in fields:
			g.scale_cost_in_circle(z.centre_m, z.radius_m, MINEFIELD_COST)
		_grids[key] = g
	return _grids[key]


## Drop the minefield-aware grids (a minefield was laid, spotted or cleared, or the map changed).
func invalidate() -> void:
	_grids.clear()

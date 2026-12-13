class_name Ambushes
extends RefCounted
## Units lying in ambush: they fire only when fired upon until an enemy their side sees comes
## within [constant SPRING_M], or they are hit; then they open fire.

## An ambush opens fire on enemies this close.
const SPRING_M := 400.0

var _units: Dictionary[SimUnit, bool] = {}


## Put [param u] in ambush, unless its fire discipline was set to something other than open
## fire.
func lay(u: SimUnit) -> void:
	if u.combat_mode == Stance.CombatMode.OPEN_FIRE:
		u.combat_mode = Stance.CombatMode.DO_NOT_FIRE_UNLESS_FIRED_UPON
		_units[u] = true


## Spring the ambushes the enemy walked into or that were fired on.
func spring(world: SimWorld, knowledge: SideKnowledge) -> void:
	for u: SimUnit in _units.keys():
		var near := knowledge.visible().any(
			func(t: SimUnit) -> bool: return t.position_m.distance_to(u.position_m) < SPRING_M
		)
		if near or world.time_s - u.last_hit_s < 5.0 or not u.is_active():
			end(u)


## End [param u]'s ambush: back to open fire.
func end(u: SimUnit) -> void:
	if _units.erase(u) and u.combat_mode == Stance.CombatMode.DO_NOT_FIRE_UNLESS_FIRED_UPON:
		u.combat_mode = Stance.CombatMode.OPEN_FIRE

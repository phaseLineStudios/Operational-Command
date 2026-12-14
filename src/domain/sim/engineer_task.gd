class_name EngineerTask
extends RefCounted
## An engineer job: lay or clear a minefield, blow a crossing or bridge a gap.

enum Kind { MINE, DEMOLITION, BRIDGE, CLEAR }

var unit: SimUnit
var kind: Kind
var target_m: Vector2
## Seconds of work on site needed.
var duration_s: float
## Seconds of work done.
var worked_s: float = 0.0
var started: bool = false
## Set on completion: false when there was nothing to bridge or demolish there.
var succeeded: bool = false


## Engineer stores the task uses up.
static func ammo_for(k: Kind) -> Ammo.Type:
	match k:
		Kind.MINE:
			return Ammo.Type.ENGINEER_MINE
		Kind.DEMOLITION:
			return Ammo.Type.ENGINEER_DEMO
	return Ammo.Type.ENGINEER_BRIDGE


## [param u] has the stores a [param k] task uses up (clearing uses none).
static func has_stores(u: SimUnit, k: Kind) -> bool:
	return k == Kind.CLEAR or u.ammo.get(ammo_for(k), 0) >= 1

class_name ReconSystem
extends SimSystem
## Scouts on a recon task. At the first sight of an enemy they halt where they are, to watch it
## and report (the contact report goes out with the sighting). Shot at, they pull back out of
## its sight and watch from there. A new order sends them on; they halt again only for an enemy
## they had not seen yet.

## How far scouts pull back when they are shot at, m.
const PULL_BACK_M := 300.0
## Shot at this recently counts as under fire now, s.
const SHOT_AT_S := 1.0

var _known: Dictionary[SimUnit, Dictionary] = {}  # scout -> enemies it has halted for


func tick(world: SimWorld, _dt: float) -> void:
	for u in world.units:
		if u.posture != SimUnit.Posture.RECON or not u.is_active():
			_known.erase(u)
			continue
		if u.mover.withdrawing and u.is_moving():
			continue
		if world.time_s - u.shot_at_s < SHOT_AT_S:
			if world.orders.retreat(u, PULL_BACK_M) == SimOrders.Result.OK:
				u.posture = SimUnit.Posture.RECON  # it keeps watching from where it ends up
			continue
		if not _known.has(u):
			_known[u] = {}
		var known: Dictionary = _known[u]
		var fresh := false
		for t in world.spotting.targets_of(u):
			if not known.has(t):
				known[t] = true
				fresh = true
		if fresh and u.is_moving():
			u.mover.stop()


## Forget [param u] (it left the mission).
func forget(u: SimUnit) -> void:
	_known.erase(u)
	for known: Dictionary in _known.values():
		known.erase(u)

class_name SimSystem
extends RefCounted
## One part of the simulation (movement, spotting, combat ...). The world ticks its systems in
## a fixed order every [constant SimWorld.TICK_S].


## Advance by [param dt] seconds.
func tick(_world: SimWorld, _dt: float) -> void:
	pass

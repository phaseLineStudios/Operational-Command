class_name SimEvents
extends RefCounted
## Everything that happens in a mission, as signals the radio, map and debrief listen to.
##
## Systems emit these; the simulation itself never listens to them.

## [param unit] reached its destination.
signal move_arrived(unit: SimUnit)
## [param unit] was put out of the exercise by MILES hits from [param source].
signal miles_killed(unit: SimUnit, source: SimUnit)
## MILES counted [param men] of [param unit] out, hit by [param source]'s lasers (no one hurt).
signal miles_hit(unit: SimUnit, men: int, source: SimUnit)
## MILES put [param vehicle] of [param unit] out of the exercise, hit by [param source].
signal miles_vehicle_out(unit: SimUnit, vehicle: SimVehicle, source: SimUnit)
## [param unit], held back until now, joined the mission ([method SimWorld.join]).
signal unit_joined(unit: SimUnit)
## [param unit] cannot continue (no path, impassable ground).
signal move_blocked(unit: SimUnit)
## [param observer] can now see [param target].
signal contact_gained(observer: SimUnit, target: SimUnit)
## [param observer] can no longer see [param target].
signal contact_lost(observer: SimUnit, target: SimUnit)
## [param observer] began to hear [param target]'s vehicles moving, without seeing them.
signal contact_heard(observer: SimUnit, target: SimUnit)
## [param attacker] fired [param ammo] at [param target].
signal unit_fired(attacker: SimUnit, target: SimUnit, ammo: Ammo.Type)
## [param unit] lost [param casualties] soldiers to [param source] (null when unknown, e.g. a
## mine or artillery).
signal unit_damaged(unit: SimUnit, casualties: int, cause: Cause, source: SimUnit)
## [param unit] has no soldiers left.
signal unit_destroyed(unit: SimUnit)
## [param vehicle] of [param unit] was immobilised, lost its weapons or was destroyed (see its
## state), by [param source] if known.
signal vehicle_damaged(unit: SimUnit, vehicle: SimVehicle, source: SimUnit)
## [param unit] gave up.
signal unit_surrendered(unit: SimUnit)
## [param unit]'s morale band changed.
signal morale_changed(unit: SimUnit, previous: SimUnit.MoraleState, current: SimUnit.MoraleState)
## [param unit]'s stock of [param ammo] crossed a threshold.
signal ammo_level_changed(unit: SimUnit, ammo: Ammo.Type, level: SimUnit.Level)
## [param unit]'s fuel crossed a threshold.
signal fuel_level_changed(unit: SimUnit, level: SimUnit.Level)
## [param supplier] began handing ammunition ([param fuel] false) or fuel to [param receiver].
signal resupply_started(supplier: SimUnit, receiver: SimUnit, fuel: bool)
## The transfer ended: receiver full, someone moved off, or the supplier ran dry.
signal resupply_finished(supplier: SimUnit, receiver: SimUnit, fuel: bool)
## [param supplier] has nothing left of that kind.
signal supplier_exhausted(supplier: SimUnit, fuel: bool)
## A fire mission was accepted.
signal fire_mission_confirmed(mission: FireMission)
## The guns fired round [param round_index] of [param mission].
signal rounds_shot(mission: FireMission, round_index: int)
## "Splash": the first round lands in a few seconds.
signal rounds_splash(mission: FireMission)
## A round landed at [param position_m].
signal round_impact(mission: FireMission, position_m: Vector2)
## [param observer] reports the effect of a finished mission.
signal damage_assessed(observer: SimUnit, mission: FireMission)
## An engineer task was accepted / work began on site / work finished.
signal engineer_task_confirmed(task: EngineerTask)
signal engineer_task_started(task: EngineerTask)
## [param task].succeeded tells whether there was something to bridge or demolish.
signal engineer_task_completed(task: EngineerTask)
## A minefield was laid, spotted by a side or cleared.
signal minefield_changed(field: SimZone)
## [param unit] got lost, bogged down, stuck, or recovered (NONE).
signal hazard_changed(unit: SimUnit, previous: SimUnit.Hazard, current: SimUnit.Hazard)

## Why a unit lost soldiers.
enum Cause { DIRECT_FIRE, ARTILLERY, MINE }

class_name FireMission
extends RefCounted
## One artillery or mortar fire mission, from the call to the damage report.

## Who fires.
var unit: SimUnit
var target_m: Vector2
var ammo: Ammo.Type
var rounds: int
## Seconds from the call until each round leaves the tube.
var shot_times_s: Array[float] = []
## Seconds each round flies.
var flight_s: float
## Mission time the mission was accepted.
var started_s: float
## Rounds fired / landed so far.
var shot: int = 0
var landed: int = 0
var splash_called: bool = false
## Soldiers the mission took out, and the ids of units it hurt (for the report).
var casualties: int = 0
var units_hit: Dictionary[String, bool] = {}


## Seconds after [member started_s] the last round lands.
func end_s() -> float:
	return shot_times_s[shot_times_s.size() - 1] + flight_s

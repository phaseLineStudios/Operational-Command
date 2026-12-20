class_name SimUnit
extends RefCounted
## One unit during a mission: where it is, what it has left and what it is doing.
##
## Its [member template] is shared with every unit of the same type and is never changed;
## everything that changes in play lives here and is saved through [method to_state].

## Combat posture set by attack / defend / recon orders.
enum Posture { NONE, ATTACK, DEFEND, RECON }
## Morale band; see [method morale_state].
enum MoraleState { STEADY, SHAKEN, BROKEN }
## How full a supply (ammunition or fuel) is, against the template's thresholds.
enum Level { OK, LOW, CRITICAL, EMPTY }
## Movement trouble from the environment.
enum Hazard { NONE, LOST, BOGGED, STUCK }
## Who decides whether its teams ride: the unit itself (out to fight, in to move), a
## "dismount" order (out, moves included, until "mount up"), or "mount up" (in until it next
## moves, then the unit decides again).
enum Mounting { AUTO, STAY_OUT, STAY_IN }

## Morale below this is shaken.
const SHAKEN_BELOW := 0.6
## Morale below this is broken.
const BROKEN_BELOW := 0.3
## Fuel every fuel-using unit carries (the old game's default for all units).
const FUEL_CAPACITY := 100.0
## Fuel fraction at or below which fuel is low / critical.
const FUEL_LOW := 0.25
const FUEL_CRITICAL := 0.1

## Mission-unique id (the scenario's placement id or the deployed unit id).
var id: String
var callsign: String
## The unit type. Read-only.
var template: UnitData
var side: Stance.Side
## True for units the player commands.
var playable: bool
## Who runs the unit when the player does not (see [enum PlacedUnit.RunBy]).
var control: PlacedUnit.RunBy = PlacedUnit.RunBy.TASKS_THEN_COMMANDER
## The commander keeps the unit where it is (see [member PlacedUnit.stay_put]).
var stay_put: bool = true
var position_m: Vector2
var combat_mode: Stance.CombatMode = Stance.CombatMode.OPEN_FIRE
var behaviour: Stance.Behaviour = Stance.Behaviour.SAFE
var posture: Posture = Posture.NONE
## Soldiers able to fight: its crews and teams. Setting it takes men away (teams first) or adds
## them to the first team.
var strength: float:
	get:
		return Loadout.men(self)
	set(value):
		Loadout.set_men(self, roundi(value))
## Its vehicles, each with crew, weapons and rounds.
var vehicles: Array[SimVehicle] = []
## Its soldiers who fight on foot when out of their vehicles.
var teams: Array[SimTeam] = []
## Rounds no weapon holds: engineer stores, smoke, flares.
var stores: Dictionary[Ammo.Type, int] = {}
## [member stores] when full.
var store_caps: Dictionary[Ammo.Type, int] = {}
## Rounds it can hold per type with what it has left (a copy; see [method Loadout.capacity]).
var ammo_caps: Dictionary[Ammo.Type, int]:
	get:
		return Loadout.capacity(self)
## Soldiers wounded so far (for the debrief).
var injured: float = 0.0
## How well the unit holds together, 0–1; falls with casualties.
var cohesion: float = 1.0
## 0–1; see [method morale_state].
var morale: float
var experience: float = 0.0
## Rounds left per ammunition type, in vehicles, with teams and in stores (a copy: change them
## with [method SupplySystem.change_ammo] or [method Loadout.change_rounds]).
var ammo: Dictionary[Ammo.Type, int]:
	get:
		return Loadout.rounds(self)
## Fuel left; only meaningful when [method uses_fuel].
var fuel: float = FUEL_CAPACITY
## Stock a supply unit can hand out ("fuel", or anything else as ammunition), copied from the
## template so each supply unit has its own.
var stock: Dictionary[String, float] = {}
## Gave up; out of action but not destroyed.
var surrendered: bool = false
## Exercise gear (MILES): it fires blanks, and a laser hit from another MILES unit counts in
## [member miles_loss] instead of hurting anyone.
var miles: bool = false
## Radio voice chosen in the editor; empty: [VoiceCast] picks one.
var voice: String = ""
## Soldiers MILES counts as hit; at [member strength] the unit is out of the exercise.
var miles_loss: float = 0.0
## Movement state and path.
var mover := UnitMover.new()
## Metres moved in the last tick (fuel use).
var moved_m: float = 0.0
## Metres climbed in the last tick (fuel use).
var climb_m: float = 0.0
## Seconds since the unit last moved (digging in).
var stationary_s: float = 0.0
## Mission time this unit was last hit, or -INF.
var last_hit_s: float = -INF
## Mission time it was last shot at, hit or not, or -INF.
var shot_at_s: float = -INF
## Mission time each enemy last fired at this unit, by unit id (return fire).
var fired_on_by: Dictionary[String, float] = {}
## Mission time the first of its weapons may fire again.
var next_shot_s: float = 0.0
## Whether its teams get in and out by themselves or stay out as ordered.
var mounting: Mounting = Mounting.AUTO
## Where its vehicles face, radians (as [method Vector2.angle]): where it last drove, or its last
## target when standing.
var facing_rad: float = 0.0
var hazard: Hazard = Hazard.NONE
## Seconds spent in the current hazard.
var hazard_s: float = 0.0
## Wander while lost, metres per second.
var drift_mps: Vector2 = Vector2.ZERO


## A unit at full strength placed by the scenario, or carrying [param state] over from the
## campaign.
static func create(placed: PlacedUnit, p_template: UnitData, state: UnitState = null) -> SimUnit:
	var u := SimUnit.new()
	u.id = placed.id
	u.callsign = placed.callsign
	u.template = p_template
	u.side = placed.side
	u.playable = placed.playable
	u.control = placed.control
	u.stay_put = placed.stay_put
	u.miles = placed.miles
	u.voice = placed.voice
	u.position_m = placed.position_m
	u.combat_mode = placed.combat_mode
	u.behaviour = placed.behaviour
	u.morale = p_template.morale
	Loadout.build(u)
	u.stock = p_template.throughput.duplicate()
	u.experience = p_template.base_experience
	if state:
		Loadout.restore(u, state)
		u.injured = state.injured
		u.cohesion = state.cohesion
		u.experience = state.experience
		for t: Ammo.Type in state.ammo:
			u.set_rounds(t, state.ammo[t])
	return u


## The state to carry into the next mission of a campaign.
func to_state() -> UnitState:
	var s := UnitState.new()
	Loadout.save(self, s)
	s.injured = injured
	s.cohesion = cohesion
	s.experience = experience
	s.ammo = ammo.duplicate()
	return s


## Set the rounds of [param t] to [param n], as far as the weapons and stores take them.
func set_rounds(t: Ammo.Type, n: int) -> void:
	var have: int = ammo.get(t, 0)
	Loadout.change_rounds(self, t, n - have)


## Still fighting: not destroyed, not surrendered and not put out by MILES.
func is_active() -> bool:
	return is_alive() and not miles_out()


## Not destroyed and not surrendered; a unit put out by MILES is still alive, and live
## rounds can still hit it.
func is_alive() -> bool:
	return strength > 0.0 and not surrendered


## Put out of the exercise by MILES hits (an umpire can reset it).
func miles_out() -> bool:
	return miles and miles_loss >= strength


## The umpire's reset: every MILES hit on it is cleared.
func reset_miles() -> void:
	miles_loss = 0.0
	for v in vehicles:
		v.miles_out = false


## Strength left as a fraction of the template's, 0–1.
func strength_ratio() -> float:
	return clampf(strength / maxf(template.strength, 1.0), 0.0, 1.0)


## Strength still in the fight as a fraction of the template's, 0–1: [method strength_ratio]
## less those MILES has counted out.
func fighting_ratio() -> float:
	return clampf((strength - miles_loss) / maxf(template.strength, 1.0), 0.0, 1.0)


func morale_state() -> MoraleState:
	if morale < BROKEN_BELOW:
		return MoraleState.BROKEN
	if morale < SHAKEN_BELOW:
		return MoraleState.SHAKEN
	return MoraleState.STEADY


## True when moving this tick, false when stopped, paused or blocked.
func is_moving() -> bool:
	return mover.state == UnitMover.State.MOVING


## How it moves now: its template's way while one of its vehicles can drive, else on foot.
func mobility() -> Mobility.Profile:
	if vehicles.is_empty():
		return template.mobility
	for v in vehicles:
		if Loadout.drives(v):
			return template.mobility
	return Mobility.Profile.FOOT


## Top speed now, km/h: its vehicles', or walking pace when it has none that drive or some of
## its soldiers are on foot.
func speed_kph() -> float:
	if vehicles.is_empty():
		return template.speed_kph
	if mobility() == Mobility.Profile.FOOT or Loadout.any_on_foot(self):
		return minf(template.speed_kph, UnitData.FOOT_KPH)
	return template.speed_kph


## Foot units walk; everything else burns fuel.
func uses_fuel() -> bool:
	return mobility() != Mobility.Profile.FOOT


## Has a vehicle not yet destroyed.
func is_vehicle() -> bool:
	for v in vehicles:
		if v.state != SimVehicle.State.DESTROYED:
			return true
	return false


## Can fire missions: carries mortar or artillery rounds.
func is_artillery() -> bool:
	var caps := ammo_caps
	for t: Ammo.Type in caps:
		if caps[t] > 0 and Ammo.is_indirect(t):
			return true
	return false


## Can lay mines, blow crossings or bridge gaps.
func is_engineer() -> bool:
	if template.is_engineer:
		return true
	var caps := ammo_caps
	for t: Ammo.Type in caps:
		if caps[t] > 0 and Ammo.is_engineer(t):
			return true
	return false


## Level of ammunition [param t] against what it can hold now; OK when it holds none.
func ammo_level(t: Ammo.Type) -> Level:
	var cap: int = ammo_caps.get(t, 0)
	if cap <= 0:
		return Level.OK
	var have: int = ammo.get(t, 0)
	return _level(float(have) / cap, template.ammo_low_threshold, template.ammo_critical_threshold)


func fuel_level() -> Level:
	if not uses_fuel():
		return Level.OK
	return _level(fuel / FUEL_CAPACITY, FUEL_LOW, FUEL_CRITICAL)


static func _level(ratio: float, low: float, critical: float) -> Level:
	if ratio <= 0.0:
		return Level.EMPTY
	if ratio <= critical:
		return Level.CRITICAL
	if ratio <= low:
		return Level.LOW
	return Level.OK

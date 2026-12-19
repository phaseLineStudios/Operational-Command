class_name SimWorld
extends RefCounted
## A running mission: the units, the battlefield and the systems that move them.
##
## Pure and deterministic: no scene tree and no wall clock, so the same seed and the same orders
## always give the same mission. Presentation calls [method advance] each frame, reads
## [member units] and listens to [member events]; orders go through [member orders].

## Emitted when the mission starts, pauses, resumes or ends.
signal state_changed(previous: State, current: State)
## A tick finished; everything that happened in it has been signalled.
signal stepped

## Mission lifecycle.
enum State { INIT, RUNNING, PAUSED, COMPLETED }

## Fixed simulation step in seconds (5 Hz, as before).
const TICK_S := 0.2
## Most ticks [method advance] runs per call; time beyond that is dropped.
const MAX_CATCH_UP_TICKS := 25
## Light level at night, as a fraction of daylight spotting range.
const NIGHT_LIGHT := 0.35
## Hours of the dawn and dusk ramps between night and day light.
const DAWN_H := Vector2(5.0, 7.0)
const DUSK_H := Vector2(18.0, 20.0)

var state: State = State.INIT
## Mission time in seconds.
var time_s: float = 0.0
## Ticks run so far.
var ticks: int = 0
## Mission seconds per real second.
var time_scale: float = 1.0:
	set(v):
		time_scale = maxf(v, 0.0)
## Time of day the mission starts, seconds after midnight.
var start_time_of_day_s: float = 12.0 * 3600.0
var weather := Weather.new()
## This mission's copy of the map; bridges and demolitions change it, not the content file.
var terrain_data: TerrainData
var terrain: TerrainModel
var navigation: Navigation
var paths: MissionPaths
var effects: TerrainEffectsConfig
var rng := RandomNumberGenerator.new()
var events := SimEvents.new()
var los: LineOfSight
var orders: SimOrders
var units: Array[SimUnit] = []
## Units held back until a trigger brings them in ([method join]); not in [member units] yet.
var waiting: Array[SimUnit] = []
## Smoke, illumination and minefields currently on the map.
var zones: Array[SimZone] = []

var movement := MovementSystem.new()
var hazards := HazardSystem.new()
var fuel := FuelSystem.new()
var spotting := SpottingSystem.new()
var combat := CombatSystem.new()
var artillery := ArtillerySystem.new()
var engineers := EngineerSystem.new()
var morale := MoraleSystem.new()
var supply := SupplySystem.new()
var recon := ReconSystem.new()

var _systems: Array[SimSystem] = [
	hazards, movement, fuel, spotting, recon, combat, artillery, engineers, morale, supply
]
var _by_id: Dictionary[String, SimUnit] = {}
var _accum_s: float = 0.0


## A mission on [param map]. [param seed] 0 picks a random seed.
func _init(
	map: TerrainData,
	brushes: Dictionary[String, TerrainBrush],
	p_effects: TerrainEffectsConfig,
	seed: int = 0
) -> void:
	terrain_data = map.duplicate()
	terrain_data.lines = map.lines.duplicate()
	terrain = TerrainModel.new(terrain_data, brushes)
	navigation = Navigation.new(terrain)
	paths = MissionPaths.new(self)
	effects = p_effects
	los = LineOfSight.new(self)
	orders = SimOrders.new(self)
	if seed == 0:
		rng.randomize()
	else:
		rng.seed = seed


## Take the scenario's weather and start time, and place its pre-placed units.
## [param templates] maps unit ids to their [UnitData]; unknown ones are skipped.
func load_scenario(scenario: ScenarioData, templates: Dictionary[String, UnitData]) -> void:
	weather = scenario.weather
	start_time_of_day_s = parse_time_of_day(scenario.start_time)
	var held := {}
	for t in scenario.triggers:
		for i in t.synced_units:
			held[i] = true
	for i in scenario.units.size():
		var placed := scenario.units[i]
		var template: UnitData = templates.get(placed.unit_id)
		if template == null:
			continue
		if held.has(i):
			hold_unit(SimUnit.create(placed, template))
		else:
			add_unit(SimUnit.create(placed, template))
	for m in scenario.minefields:
		add_zone(SimZone.new(SimZone.Kind.MINEFIELD, m.position_m, m.radius_m, m.side, INF))


func add_unit(u: SimUnit) -> void:
	units.append(u)
	_by_id[u.id] = u


## Hold [param u] back: it is not in the mission until [method join].
func hold_unit(u: SimUnit) -> void:
	waiting.append(u)
	_by_id[u.id] = u


## Bring the held-back unit [param id] into the mission where it stands; false if no unit
## with that id is waiting.
func join(id: String) -> bool:
	var u: SimUnit = _by_id.get(id)
	if u == null or not u in waiting:
		return false
	waiting.erase(u)
	units.append(u)
	events.unit_joined.emit(u)
	return true


## Take [param u] out of the mission where it stands, as if held back (an exercise force sent
## home): nobody sees it, shoots at it or supplies it any more; [method join] brings it back.
func withdraw(u: SimUnit) -> bool:
	if not u in units:
		return false
	u.mover.stop()
	units.erase(u)
	waiting.append(u)
	spotting.forget(self, u)
	recon.forget(u)
	supply.forget(self, u)
	return true


## The unit with [param id], held back or not, or null.
func unit(id: String) -> SimUnit:
	return _by_id.get(id)


## The unit with [param callsign] (case ignored), or null.
func unit_by_callsign(callsign: String) -> SimUnit:
	for u in units:
		if u.callsign.nocasecmp_to(callsign) == 0:
			return u
	return null


## Units still fighting on [param side].
func active_on(side: Stance.Side) -> Array[SimUnit]:
	return units.filter(func(u: SimUnit) -> bool: return u.side == side and u.is_active())


## Units still fighting against [param u].
func enemies_of(u: SimUnit) -> Array[SimUnit]:
	return active_on(Stance.Side.ENEMY if u.side == Stance.Side.FRIEND else Stance.Side.FRIEND)


func add_zone(z: SimZone) -> void:
	zones.append(z)


func zones_of(kind: SimZone.Kind) -> Array[SimZone]:
	return zones.filter(func(z: SimZone) -> bool: return z.kind == kind)


## Seconds after midnight now.
func time_of_day_s() -> float:
	return fmod(start_time_of_day_s + time_s, 86400.0)


## Daylight at [param p_m], 0–1: [constant NIGHT_LIGHT] at night, 1 by day or under
## illumination rounds.
func light_at(p_m: Vector2) -> float:
	var h := time_of_day_s() / 3600.0
	var day := 1.0
	if h < DAWN_H.x or h >= DUSK_H.y:
		day = 0.0
	elif h < DAWN_H.y:
		day = inverse_lerp(DAWN_H.x, DAWN_H.y, h)
	elif h >= DUSK_H.x:
		day = inverse_lerp(DUSK_H.y, DUSK_H.x, h)
	if day < 1.0:
		for z in zones_of(SimZone.Kind.ILLUMINATION):
			if z.contains(p_m):
				return 1.0
	return lerpf(NIGHT_LIGHT, 1.0, day)


## Call after the mission map changed (bridge built or blown, minefield laid); give
## [param area_m] when only lines changed and only there, so routes are patched, not rebuilt.
func terrain_changed(area_m := Rect2()) -> void:
	navigation.invalidate(area_m)
	paths.invalidate(area_m)


func start() -> void:
	if state == State.INIT:
		_set_state(State.RUNNING)


func pause() -> void:
	if state == State.RUNNING:
		_set_state(State.PAUSED)


func resume() -> void:
	if state == State.PAUSED:
		_set_state(State.RUNNING)


## End the mission; further ticks do nothing.
func complete() -> void:
	if state != State.COMPLETED:
		_set_state(State.COMPLETED)


## Run as many ticks as [param real_dt] seconds cover at [member time_scale].
func advance(real_dt: float) -> void:
	if state != State.RUNNING:
		return
	# At most MAX_CATCH_UP_TICKS per call, so one long frame cannot snowball into a freeze.
	_accum_s = minf(_accum_s + real_dt * time_scale, (MAX_CATCH_UP_TICKS + 0.5) * TICK_S)
	while _accum_s >= TICK_S and state == State.RUNNING:
		_accum_s -= TICK_S
		step()


## Run exactly one tick (also while paused, for single-stepping).
func step() -> void:
	if state == State.COMPLETED:
		return
	ticks += 1
	time_s = ticks * TICK_S
	zones = zones.filter(func(z: SimZone) -> bool: return z.expires_s > time_s)
	for s in _systems:
		s.tick(self, TICK_S)
	stepped.emit()


## Seconds after midnight of an ISO time such as "1983-01-01T05:30:00"; noon if unreadable.
static func parse_time_of_day(iso: String) -> float:
	var parts := iso.get_slice("T", 1).split(":")
	if parts.size() < 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return 12.0 * 3600.0
	var secs := parts[2].to_float() if parts.size() > 2 else 0.0
	return parts[0].to_int() * 3600.0 + parts[1].to_int() * 60.0 + secs


func _set_state(next: State) -> void:
	var prev := state
	state = next
	state_changed.emit(prev, next)

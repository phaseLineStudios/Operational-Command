class_name Commander
extends RefCounted
## Runs one side's non-player units that have no scripted task left (see
## [enum PlacedUnit.RunBy]), following the scenario's [CommanderIntent]:
## [br]- DEFEND: hold the HOLD areas, or where each unit stands.
## [br]- ATTACK: take the TAKE areas in order (or the nearest known enemy): a third of the
##   units, the longest-ranged, give fire support from overwatch, the rest swing round a flank
##   and assault, and one unit of four or more waits in reserve until the assault is worn.
## [br]- DELAY: hold, and fall back to the next FALL_BACK area when the enemy comes close.
## [br]- SCREEN: watch (recon posture) and fall back early.
## [br]Units that may leave their spot ([member SimUnit.stay_put] off) hold on the best ground
## near it, and lie in ambush (fire only when fired upon or the enemy is close) where it
## conceals them. Guns fire on enemies the side sees now. The commander re-plans every few
## seconds, sooner on harder difficulty; it knows only what its side has seen.

## What a unit has been told to do.
enum Job { NONE, HOLD, OVERWATCH, FLANK, ASSAULT, FALL_BACK, RESERVE }

## Seconds between plans, by [enum ScenarioData.Difficulty].
const PLAN_S: Array[float] = [30.0, 15.0, 8.0]
## The reserve joins when the assault is down to this share of its strength, by difficulty.
const RESERVE_AT: Array[float] = [0.4, 0.6, 0.8]
## How far a unit looks for better ground around its spot.
const GROUND_M := 250.0
## Ground at least this concealing is used for an ambush.
const AMBUSH_COVER := 0.4
## Furthest overwatch from the objective, and how wide the flanking swing is.
const OVERWATCH_M := 800.0
const FLANK_M := 400.0
## Close enough to a spot to count as there.
const ARRIVE_M := 60.0
## Enemies this close make a delaying (or screening) unit fall back.
const DELAY_WITHDRAW_M := 600.0
const SCREEN_WITHDRAW_M := 1200.0
## A TAKE area is taken when own units are in it and no enemy was seen in it this long.
const TAKEN_S := 60.0

var side: Stance.Side
## The orders in force; triggers change them.
var intent: CommanderIntent
var knowledge: SideKnowledge
var plan_s: float
var reserve_at: float

var _jobs: Dictionary[SimUnit, Job] = {}
var _spots: Dictionary[SimUnit, Vector2] = {}
var _anchors: Dictionary[SimUnit, Vector2] = {}
var _hold_areas: Dictionary[SimUnit, Vector2] = {}
var _given: Dictionary[SimUnit, bool] = {}
var _withheld: Dictionary[SimUnit, bool] = {}
var _ambushes := Ambushes.new()
var _taken: Dictionary[IntentArea, bool] = {}
var _fires: FirePlanner
var _reserve_in := false
var _next_plan_s := 0.0


func _init(
	p_intent: CommanderIntent, difficulty: ScenarioData.Difficulty = ScenarioData.Difficulty.NORMAL
) -> void:
	side = p_intent.side
	intent = CommanderIntent.new()
	intent.side = side
	intent.posture = p_intent.posture
	intent.areas = p_intent.areas.duplicate()
	knowledge = SideKnowledge.new(side)
	_fires = FirePlanner.new(side, knowledge)
	plan_s = PLAN_S[difficulty]
	reserve_at = RESERVE_AT[difficulty]


## Hand [param u] to the commander now, whatever its control or tasks.
func give(u: SimUnit) -> void:
	_given[u] = true
	_withheld.erase(u)
	_next_plan_s = 0.0


## Take [param u] from the commander; it holds where it is.
func withhold(u: SimUnit) -> void:
	_withheld[u] = true
	_given.erase(u)


## True if [param u] is run by this commander.
func runs(u: SimUnit) -> bool:
	return _jobs.has(u)


## What [param u] was told to do; NONE if the commander does not run it.
func job_of(u: SimUnit) -> Job:
	return _jobs.get(u, Job.NONE)


## Re-plan at the next tick (the orders changed); [param new_posture] also puts the reserve
## back in reserve.
func replan(new_posture := false) -> void:
	_next_plan_s = 0.0
	if new_posture:
		_reserve_in = false


func tick(world: SimWorld, tasks: TaskSystem) -> void:
	knowledge.update(world)
	_ambushes.spring(world, knowledge)
	if world.time_s < _next_plan_s:
		return
	_next_plan_s = world.time_s + plan_s
	var troops: Array[SimUnit] = []
	var guns: Array[SimUnit] = []
	var rear: Array[SimUnit] = []
	for u in _units(world, tasks):
		if u.is_artillery():
			guns.append(u)
		elif u.template.role in ["LOGI", "SUPPORT", "HQ"]:
			rear.append(u)
		else:
			troops.append(u)
	_fires.plan(world, guns)
	_share_hold_areas(troops)
	for u in guns + rear:
		_hold(world, u, _anchors[u])
	match intent.posture:
		CommanderIntent.Posture.ATTACK:
			_attack(world, troops)
		CommanderIntent.Posture.DELAY, CommanderIntent.Posture.SCREEN:
			_delay(world, troops)
		_:
			for u in troops:
				_hold(world, u, _hold_anchor(u))


func _units(world: SimWorld, tasks: TaskSystem) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in world.active_on(side):
		if _commands(u, tasks):
			out.append(u)
			if not _anchors.has(u):
				_anchors[u] = u.position_m
				_jobs[u] = Job.NONE
	for u: SimUnit in _jobs.keys():
		if u not in out:
			_release(world, u)
	return out


func _commands(u: SimUnit, tasks: TaskSystem) -> bool:
	if u.playable or _withheld.has(u):
		return false
	if _given.has(u):
		return true
	if u.control == PlacedUnit.RunBy.TASKS_ONLY:
		return false
	var r := tasks.runner_for(u)
	return u.control == PlacedUnit.RunBy.COMMANDER or r == null or r.is_done()


func _release(world: SimWorld, u: SimUnit) -> void:
	_ambushes.end(u)
	if _withheld.has(u) and u.is_active():
		world.orders.hold(u)
	_jobs.erase(u)
	_spots.erase(u)


#region Plays


func _hold_anchor(u: SimUnit) -> Vector2:
	return _anchors[u] if u.stay_put else _hold_areas.get(u, _anchors[u])


## Share the free units out over the HOLD areas, nearest first, at most an even share each.
func _share_hold_areas(troops: Array[SimUnit]) -> void:
	_hold_areas.clear()
	var areas := _areas(IntentArea.Kind.HOLD)
	var free := troops.filter(func(u: SimUnit) -> bool: return not u.stay_put)
	if areas.is_empty() or free.is_empty():
		return
	var cap := ceili(float(free.size()) / areas.size())
	var pairs: Array[Array] = []  # [distance, unit, area index]
	for u: SimUnit in free:
		for i in areas.size():
			pairs.append([u.position_m.distance_to(areas[i].center_m), u, i])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var counts: Array[int] = []
	counts.resize(areas.size())
	for p in pairs:
		var u: SimUnit = p[1]
		var i: int = p[2]
		if not _hold_areas.has(u) and counts[i] < cap:
			_hold_areas[u] = areas[i].center_m
			counts[i] += 1


func _attack(world: SimWorld, troops: Array[SimUnit]) -> void:
	if troops.is_empty():
		return
	var area := _objective_area(world, troops)
	var objective := area.center_m if area else knowledge.nearest(centroid(troops))
	if not objective.is_finite():
		for u in troops:
			_hold(world, u, _hold_anchor(u))
		return
	var ranked := troops.duplicate()
	ranked.sort_custom(
		func(a: SimUnit, b: SimUnit) -> bool:
			return (
				a.template.range_m > b.template.range_m
				or (a.template.range_m == b.template.range_m and a.id < b.id)
			)
	)
	var n := ranked.size()
	var reserve: SimUnit = ranked.back() if n >= 4 else null
	var support: Array[SimUnit] = []
	if n >= 2:
		support = ranked.slice(0, maxi(1, n / 3))
	var assault: Array[SimUnit] = []
	for u: SimUnit in ranked:
		if u not in support and (u != reserve or _reserve_in):
			assault.append(u)
	if reserve and not _reserve_in and _strength(assault) < reserve_at:
		_reserve_in = true
		assault.append(reserve)
	var from := centroid(troops)
	var back := (from - objective).normalized() if from != objective else Vector2.DOWN
	for u: SimUnit in support:
		var reach := minf(u.template.range_m * 0.9, OVERWATCH_M)
		_job(
			world,
			u,
			Job.OVERWATCH,
			Ground.best(world, u, objective + back * reach, 200.0, objective)
		)
	if reserve and not _reserve_in:
		_job(world, reserve, Job.RESERVE, reserve.position_m)
	var flank := _flank_point(world, objective, back)
	for u in assault:
		var close := u.position_m.distance_to(objective) < FLANK_M * 0.8
		var at_flank := _jobs[u] == Job.FLANK and u.position_m.distance_to(flank) < ARRIVE_M
		if close or at_flank or _jobs[u] == Job.ASSAULT:
			_job(world, u, Job.ASSAULT, objective)
		else:
			_job(world, u, Job.FLANK, flank)


func _objective_area(world: SimWorld, troops: Array[SimUnit]) -> IntentArea:
	for a in _areas(IntentArea.Kind.TAKE):
		if _taken.has(a):
			continue
		var ours := troops.any(
			func(u: SimUnit) -> bool: return u.position_m.distance_to(a.center_m) <= a.radius_m
		)
		var theirs := knowledge.known().any(
			func(t: SimUnit) -> bool:
				return (
					knowledge.last_position(t).distance_to(a.center_m) <= a.radius_m
					and knowledge.age_s(t, world.time_s) < TAKEN_S
				)
		)
		if ours and not theirs:
			_taken[a] = true  # held from now on
			for u in troops:
				_anchors[u] = u.position_m
			continue
		return a
	return null


func _flank_point(world: SimWorld, objective: Vector2, back: Vector2) -> Vector2:
	var left := objective + back.rotated(deg_to_rad(70.0)) * FLANK_M
	var right := objective + back.rotated(deg_to_rad(-70.0)) * FLANK_M
	if not world.terrain.contains(left):
		return right
	if not world.terrain.contains(right):
		return left
	return left if Ground.concealment(world, left) >= Ground.concealment(world, right) else right


func _delay(world: SimWorld, troops: Array[SimUnit]) -> void:
	var screen := intent.posture == CommanderIntent.Posture.SCREEN
	var withdraw_m := SCREEN_WITHDRAW_M if screen else DELAY_WITHDRAW_M
	for u in troops:
		if _jobs[u] == Job.FALL_BACK:
			if u.position_m.distance_to(_spots[u]) > ARRIVE_M and u.mover.has_destination():
				continue
			_anchors[u] = _spots[u]
		var threat := knowledge.nearest(u.position_m)
		var near := threat.is_finite() and u.position_m.distance_to(threat) < withdraw_m
		var worn := (
			not screen
			and u.strength_ratio() < 0.5
			and threat.is_finite()
			and u.position_m.distance_to(threat) < 2.0 * withdraw_m
		)
		var line := _fall_back_area(u, threat) if near or worn else null
		if line:
			var spot := (
				line.center_m
				if u.stay_put
				else Ground.best(world, u, line.center_m, line.radius_m, threat)
			)
			_job(world, u, Job.FALL_BACK, spot)
		else:
			_hold(world, u, _anchors[u] if _jobs[u] != Job.NONE else _hold_anchor(u))


## The nearest FALL_BACK area further from [param threat] than [param u] is; null if none.
func _fall_back_area(u: SimUnit, threat: Vector2) -> IntentArea:
	var best: IntentArea = null
	for a in _areas(IntentArea.Kind.FALL_BACK):
		var further := a.center_m.distance_to(threat) > u.position_m.distance_to(threat) + 100.0
		if (
			further
			and (
				best == null
				or a.center_m.distance_to(u.position_m) < best.center_m.distance_to(u.position_m)
			)
		):
			best = a
	return best


#endregion
#region Orders


## Hold around [param anchor]: exactly there when the unit stays put, otherwise on the best
## ground nearby, in ambush if that ground conceals it.
func _hold(world: SimWorld, u: SimUnit, anchor: Vector2) -> void:
	if _jobs[u] in [Job.FLANK, Job.ASSAULT, Job.OVERWATCH]:
		_anchors[u] = u.position_m  # it was sent somewhere: that is its place now
		if u.stay_put:
			anchor = u.position_m
	if u.stay_put or u.is_artillery():
		_job(world, u, Job.HOLD, anchor)
		return
	if _jobs[u] == Job.HOLD and _anchors.get(u) == anchor and _spots.has(u):
		_job(world, u, Job.HOLD, _spots[u])
		return
	_anchors[u] = anchor
	var spot := Ground.best(world, u, anchor, GROUND_M, knowledge.nearest(anchor))
	if _job(world, u, Job.HOLD, spot) and Ground.concealment(world, spot) >= AMBUSH_COVER:
		_ambushes.lay(u)


## Give [param u] [param job] at [param spot] unless it already has it; true if it has it now.
func _job(world: SimWorld, u: SimUnit, job: Job, spot: Vector2) -> bool:
	var same: bool = (
		_jobs.get(u) == job and (_spots.get(u, Vector2.INF) as Vector2).distance_to(spot) < 30.0
	)
	var off := u.position_m.distance_to(spot) > ARRIVE_M and not u.mover.has_destination()
	if same and not off:
		return true
	if job != Job.HOLD:
		_ambushes.end(u)
	var o := world.orders
	var here := u.position_m.distance_to(spot) <= ARRIVE_M
	var to := Vector2.INF if here else spot
	var r: SimOrders.Result
	match job:
		Job.FLANK, Job.FALL_BACK:
			r = o.move(
				u, spot, PathGrid.Route.COVER if job == Job.FLANK else PathGrid.Route.SHORTEST
			)
		Job.ASSAULT:
			r = o.attack(u, spot, PathGrid.Route.SHORTEST)
		_:
			var screen := intent.posture == CommanderIntent.Posture.SCREEN and job == Job.HOLD
			r = (
				o.recon(u, to, PathGrid.Route.COVER)
				if screen
				else o.defend(u, to, PathGrid.Route.COVER)
			)
	if r != SimOrders.Result.OK:
		return false
	_jobs[u] = job
	_spots[u] = spot
	return true


#endregion


func _areas(kind: IntentArea.Kind) -> Array[IntentArea]:
	var out: Array[IntentArea] = []
	for a in intent.areas:
		if a.kind == kind or (kind == IntentArea.Kind.HOLD and _taken.has(a)):
			out.append(a)
	return out


## The mean position of [param units]; INF if there are none.
static func centroid(units: Array[SimUnit]) -> Vector2:
	if units.is_empty():
		return Vector2.INF
	var sum := Vector2.ZERO
	for u in units:
		sum += u.position_m
	return sum / units.size()


static func _strength(units: Array[SimUnit]) -> float:
	if units.is_empty():
		return 0.0
	var sum := 0.0
	for u in units:
		sum += u.strength_ratio()
	return sum / units.size()

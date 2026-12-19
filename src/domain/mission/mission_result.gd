class_name MissionResult
extends RefCounted
## How a mission went: objectives, score, outcome, losses and each player unit's part in it.
##
## Score: each completed objective's points, minus [constant PER_CASUALTY] per soldier the
## player lost, [constant PER_UNIT_LOST] per player unit destroyed or surrendered and
## [constant PER_MINUTE] per full minute. The outcome compares the score with the objective
## points on offer: [constant SUCCESS_AT] or more succeeds, [constant PARTIAL_AT] or more is
## partial, less fails.

enum Outcome { SUCCESS, PARTIAL, FAILED, ABORTED }

const PER_CASUALTY := 1
const PER_UNIT_LOST := 10
const PER_MINUTE := 1
const SUCCESS_AT := 0.8
const PARTIAL_AT := 0.5
## Experience for each surviving unit, and extra on success.
const SURVIVOR_XP := 10.0
const SUCCESS_XP := 15.0


## One objective as it ended.
class ObjectiveResult:
	extends RefCounted
	var id: String
	var title: String
	var score: int
	var state: MissionObjectives.State


## Soldiers killed and wounded, vehicles destroyed and damaged.
class Losses:
	extends RefCounted
	var kia := 0
	var wia := 0
	var vehicles := 0
	var damaged := 0
	## Vehicles destroyed by type title, e.g. {"M60A3": 2}.
	var by_type: Dictionary[String, int] = {}

	## Add [param other] to these losses.
	func add(other: Losses) -> void:
		kia += other.kia
		wia += other.wia
		vehicles += other.vehicles
		damaged += other.damaged
		for title in other.by_type:
			by_type[title] = by_type.get(title, 0) + other.by_type[title]


## One player unit's mission.
class UnitResult:
	extends RefCounted
	enum Status { FIGHTING, WEAKENED, DESTROYED, SURRENDERED }
	var unit_id: String
	var template_id: String
	var callsign: String
	var title: String
	var status: Status
	var kills := 0
	var losses := Losses.new()
	var experience_gained := 0.0


var scenario_id: String
var outcome: Outcome
var elapsed_s: float
var objectives: Array[ObjectiveResult] = []
## Points from completed objectives, and all the objectives offered.
var objective_points := 0
var max_points := 0
## Penalties, as positive numbers.
var casualty_penalty := 0
var units_lost_penalty := 0
var time_penalty := 0
var score := 0
var friendly := Losses.new()
var enemy := Losses.new()
var units: Array[UnitResult] = []


## The result of [param m] in [param scenario] as it stands; [param aborted] when the player
## quit.
static func compute(m: Mission, scenario: ScenarioData, aborted := false) -> MissionResult:
	var r := MissionResult.new()
	r.scenario_id = scenario.id
	r.elapsed_s = m.world.time_s
	if scenario.briefing:
		for o in scenario.briefing.objectives:
			var o_r := ObjectiveResult.new()
			o_r.id = o.id
			o_r.title = o.title
			o_r.score = o.score
			o_r.state = m.objectives.state(o.id)
			r.objectives.append(o_r)
			r.max_points += o.score
			if o_r.state == MissionObjectives.State.SUCCESS:
				r.objective_points += o.score
	var lost_units := 0
	for u in m.world.units:
		var losses := _losses(m.record, u)
		if u.playable:
			var u_r := _unit_result(m.record, u, losses)
			r.units.append(u_r)
			lost_units += int(u_r.status >= UnitResult.Status.DESTROYED)
		var side := r.friendly if u.playable else r.enemy
		if u.playable or u.side != Stance.Side.FRIEND:
			side.add(losses)
	r.casualty_penalty = (r.friendly.kia + r.friendly.wia) * PER_CASUALTY
	r.units_lost_penalty = lost_units * PER_UNIT_LOST
	r.time_penalty = floori(r.elapsed_s / 60.0) * PER_MINUTE
	r.score = r.objective_points - r.casualty_penalty - r.units_lost_penalty - r.time_penalty
	r.outcome = Outcome.ABORTED if aborted else outcome_for(r.score, r.max_points)
	for u_r in r.units:
		if u_r.status <= UnitResult.Status.WEAKENED:
			u_r.experience_gained = (
				SURVIVOR_XP + (SUCCESS_XP if r.outcome == Outcome.SUCCESS else 0.0)
			)
	return r


## The outcome of [param score] out of [param max_points] objective points (none offered
## counts as all earned).
static func outcome_for(score: int, max_points: int) -> Outcome:
	var share := float(score) / max_points if max_points > 0 else 1.0
	if share >= SUCCESS_AT:
		return Outcome.SUCCESS
	return Outcome.PARTIAL if share >= PARTIAL_AT else Outcome.FAILED


## The mission counts as done for the campaign: the next one opens.
func completed() -> bool:
	return outcome in [Outcome.SUCCESS, Outcome.PARTIAL]


static func _losses(record: MissionRecord, u: SimUnit) -> Losses:
	var s: Vector2 = record.start.get(u.id, Vector2(u.strength, u.injured))
	var l := Losses.new()
	var lost := maxi(0, roundi(s.x - u.strength))
	l.wia = clampi(roundi(u.injured - s.y), 0, lost)
	l.kia = lost - l.wia
	var before: Array = record.start_vehicles.get(u.id, [])
	for i in u.vehicles.size():
		var v := u.vehicles[i]
		var was: int = before[i] if i < before.size() else SimVehicle.State.WORKING
		if v.state == SimVehicle.State.DESTROYED and was != SimVehicle.State.DESTROYED:
			l.vehicles += 1
			l.by_type[v.data.title] = l.by_type.get(v.data.title, 0) + 1
		elif v.state != SimVehicle.State.DESTROYED and v.state != was:
			l.damaged += 1
	return l


static func _unit_result(record: MissionRecord, u: SimUnit, losses: Losses) -> UnitResult:
	var r := UnitResult.new()
	r.unit_id = u.id
	r.template_id = u.template.id
	r.callsign = u.callsign
	r.title = u.template.title
	r.kills = record.kills.get(u.id, 0)
	r.losses = losses
	if u.surrendered:
		r.status = UnitResult.Status.SURRENDERED
	elif u.strength <= 0.0:
		r.status = UnitResult.Status.DESTROYED
	elif u.strength < u.template.strength * 0.5:
		r.status = UnitResult.Status.WEAKENED
	else:
		r.status = UnitResult.Status.FIGHTING
	return r

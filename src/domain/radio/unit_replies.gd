class_name UnitReplies
extends RefCounted
## What the player's units say on the radio: answers to orders, reports, and calls about
## what happens to them in the simulation (contact, fire, losses, supply, fire missions,
## engineer work, getting lost or bogged down).
##
## Lines come from [VoiceLines]; each unit says the same kind of line at most once per its
## cooldown. A contact is called when the side first sees an enemy and when the side loses
## it, not once per observer. Messages go into a [RadioQueue].

## Lines allies (the side's non-player units) say.
const ALLY_EVENTS: Array[String] = ["CONTACT_NEW", "CONTACT_KNOWN", "CONTACT_LOST", "CONTACT_HEARD"]
## Seconds before an enemy heard again is reported again.
const HEARD_REPEAT_S := 120.0
## Fighting strength a unit calls when it falls below it, and what it says.
const STRENGTH_BANDS: Dictionary[float, String] = {0.75: "three quarters", 0.5: "half"}
## Below this share of its strength a unit calls itself combat ineffective.
const INEFFECTIVE := 0.25

## Side whose units talk.
var side: Stance.Side
## Clock of the radio net, in seconds; cooldowns and queue times use it.
var now_s: float = 0.0
## Picks phrases; separate from the simulation's random numbers.
var rng := RandomNumberGenerator.new()

var _world: SimWorld
var _lines: VoiceLines
var _reports: UnitReports
var _queue: RadioQueue
var _last_said: Dictionary[String, float] = {}
var _engaged: Dictionary[String, bool] = {}
var _levels: Dictionary[String, SimUnit.Level] = {}
var _impacts: Dictionary[FireMission, bool] = {}
var _heard_said: Dictionary[SimUnit, float] = {}
# Supply calls of this frame, one per supplier and line: key -> [supplier, line, callsigns].
var _supply: Dictionary[String, Array] = {}
# Units hurt this frame and their fighting strength before it, for one call each.
var _hurt: Dictionary[SimUnit, float] = {}
# Vehicles lost this frame per unit: unit -> vehicle title -> count.
var _lost: Dictionary[SimUnit, Dictionary] = {}


func _init(
	world: SimWorld, lines: VoiceLines, reports: UnitReports, queue: RadioQueue, seed := 0
) -> void:
	_world = world
	_lines = lines
	_reports = reports
	_queue = queue
	side = reports.side
	rng.seed = seed
	var e := world.events
	e.move_arrived.connect(_say_event.bind("POSITION_REACHED"))
	e.move_blocked.connect(_say_event.bind("MOVEMENT_BLOCKED"))
	e.contact_gained.connect(_on_contact_gained)
	e.contact_lost.connect(_on_contact_lost)
	e.contact_heard.connect(_on_contact_heard)
	e.unit_fired.connect(_on_fired)
	e.unit_damaged.connect(_on_damaged)
	e.miles_hit.connect(_on_miles_hit)
	e.vehicle_damaged.connect(_on_vehicle_damaged)
	e.miles_vehicle_out.connect(_on_vehicle_lost)
	e.unit_destroyed.connect(_on_out_of_action.bind(false))
	e.unit_surrendered.connect(_on_out_of_action.bind(true))
	e.morale_changed.connect(_on_morale)
	e.ammo_level_changed.connect(_on_ammo)
	e.fuel_level_changed.connect(_on_fuel)
	e.resupply_started.connect(_on_resupply)
	e.resupply_finished.connect(_on_resupply_done)
	e.supplier_exhausted.connect(_on_exhausted)
	e.fire_mission_confirmed.connect(_on_mission.bind("MISSION_CONFIRMED"))
	e.rounds_shot.connect(_on_shot)
	e.rounds_splash.connect(_on_mission.bind("ROUNDS_SPLASH"))
	e.round_impact.connect(_on_impact)
	e.damage_assessed.connect(_on_assessed)
	e.engineer_task_completed.connect(_on_engineer_done)
	e.hazard_changed.connect(_on_hazard)


## Answer an order: a refusal, the report asked for, or an acknowledgement. Orders to
## units that do not take orders (unknown, enemy) get no answer.
func answer(o: RadioOrder, u: SimUnit, failure: OrderExecutor.Failure) -> void:
	if u == null or o.kind == RadioOrder.Kind.CUSTOM:
		return
	var text := ""
	if failure != OrderExecutor.Failure.NONE:
		var reason: String = OrderExecutor.Failure.keys()[failure]
		text = _pick(_lines.failures_for(reason))
	elif o.kind == RadioOrder.Kind.REPORT:
		text = _reports.report(u, o.report, o.target_callsign)
	elif o.kind != RadioOrder.Kind.FIRE:  # fire missions answer with "mission confirmed"
		text = _pick(_lines.acknowledgements_for(o.kind_name()))
	if not text.is_empty():
		_queue.push(RadioMessage.new(u, text, VoiceLine.Priority.ROUTINE, now_s))


## Say the calls gathered since the last flush (called every frame): vehicles lost and strength
## fallen, one per unit; supply, one per supplier and line ("Refueling ALPHA and BRAVO.").
func flush() -> void:
	for u in _lost:
		if u.is_active():
			var counts: Dictionary = _lost[u]
			var what := PackedStringArray()
			for title: String in counts:
				var n: int = counts[title]
				what.append("%s %s%s" % [UnitReports.count_words(n), title, "s" if n > 1 else ""])
			var up := UnitReports.vehicles_up(u)
			say(u, "VEHICLE_LOST", {"vehicles": " and ".join(what), "up": up}, str(_world.time_s))
	_lost.clear()
	for u in _hurt:
		if u.is_active():
			_strength_call(u, _hurt[u], u.fighting_ratio())
	_hurt.clear()
	for entry: Array in _supply.values():
		var supplier: SimUnit = entry[0]
		var event: String = entry[1]
		var names: PackedStringArray = entry[2]
		say(supplier, event, {"receiver": spoken_list(names)}, ",".join(names))
	_supply.clear()


## [param names] as said: A, then A and B, then A, B and C.
static func spoken_list(names: PackedStringArray) -> String:
	if names.size() < 2:
		return "".join(names)
	return ", ".join(names.slice(0, -1)) + " and " + names[-1]


## Queue line [param event] from [param u], filling [param args] into the phrase. The side's
## playable units speak; other units of the side (allies) only call contacts. Not again
## within the line's cooldown ([param topic], e.g. who it is about, keeps one apart from
## another). True if queued.
func say(u: SimUnit, event: String, args: Dictionary = {}, topic := "") -> bool:
	if u == null or u.side != side or not _lines.events.has(event):
		return false
	if not u.playable and event not in ALLY_EVENTS:
		return false
	var line := _lines.events[event]
	if line.phrases.is_empty():
		return false
	var key := "%s:%s:%s" % [u.id, event, topic]
	if line.cooldown_s > 0.0 and now_s - _last_said.get(key, -INF) < line.cooldown_s:
		return false
	_last_said[key] = now_s
	args["unit"] = u.callsign
	var text := _pick(line.phrases).format(args)
	return _queue.push(RadioMessage.new(u, text, line.priority, now_s))


# Signal handlers are methods, not lambdas: a lambda would hold this object from the world's
# signals, and this object holds the world, so neither would ever be freed.
func _say_event(u: SimUnit, event: String) -> void:
	say(u, event)


func _on_exhausted(supplier: SimUnit, fuel: bool) -> void:
	say(supplier, "REFUEL_EXHAUSTED" if fuel else "RESUPPLY_EXHAUSTED")


func _on_mission(m: FireMission, event: String) -> void:
	say(m.unit, event)


func _on_contact_gained(obs: SimUnit, t: SimUnit) -> void:
	if obs.side != side or _seen_by_another(t, obs):
		return
	var grid := _reports.grid_words(t.position_m)
	var sale := _reports.sale(t, obs)
	if _reports.designated.has(t):
		say(obs, "CONTACT_KNOWN", {"target": t.callsign, "grid": grid, "sale": sale})
		return
	var description := UnitReports.sentence(_reports.describe(t))
	var args := {
		"target": t.callsign,
		"grid": grid,
		"description": description,
		"sale": UnitReports.sentence(sale),
	}
	if say(obs, "CONTACT_NEW", args):
		_reports.designated[t] = true  # only once the player has heard the designation


# "Tracks heard to the north east, about one kilometre": once in a while per enemy, and only
# while none of the side sees it.
func _on_contact_heard(obs: SimUnit, t: SimUnit) -> void:
	if obs.side != side or _seen_by_another(t, null):
		return
	if now_s - _heard_said.get(t, -INF) < HEARD_REPEAT_S:
		return
	var to := t.position_m - obs.position_m
	var noisy := Sights.loudest(t)
	var tracks := noisy != null and noisy.data.mobility == Mobility.Profile.TRACKED
	var args := {
		"kind": "tracks" if tracks else "engines",
		"direction": RadioOrder.direction_name(to),
		"distance": distance_words(to.length()),
	}
	if say(obs, "CONTACT_HEARD", args):
		_heard_said[t] = now_s


## "five hundred metres", "one kilometre", "one and a half kilometres": [param m] to the
## nearest 500 m, as said on the radio.
static func distance_words(m: float) -> String:
	const KM: Array[String] = ["", "one", "two", "three", "four", "five"]
	var halves := clampi(roundi(m / 500.0), 1, 10)
	if halves == 1:
		return "five hundred metres"
	var whole := KM[halves / 2]
	if halves % 2 == 1:
		return "%s and a half kilometres" % whole
	return "%s kilometre%s" % [whole, "" if halves == 2 else "s"]


func _on_contact_lost(obs: SimUnit, t: SimUnit) -> void:
	_engaged.erase("%s|%s" % [obs.id, t.id])
	_engaged.erase("%s|%s" % [t.id, obs.id])
	if obs.side == side and t.is_active() and not _seen_by_another(t, null):
		say(obs, "CONTACT_LOST", {"target": _enemy_name(t)})


func _on_fired(a: SimUnit, t: SimUnit, _ammo: Ammo.Type) -> void:
	if a.side == side and _first("%s|%s" % [a.id, t.id]):
		say(a, "ENGAGING_TARGET", {"target": _enemy_name(t)})
	elif t.side == side and _first("%s|%s" % [t.id, a.id]):
		say(t, "TAKING_FIRE")


func _on_damaged(u: SimUnit, casualties: int, _cause: SimEvents.Cause, _source: SimUnit) -> void:
	if u.side != side:
		return
	var full := maxf(u.template.strength, 1.0)
	_note_hurt(u, casualties / full)
	if u.is_active() and casualties / full >= 0.25:
		var cmd := _pick(_lines.commander_names) if not _lines.commander_names.is_empty() else ""
		say(u, "COMMAND_CHANGE", {"name": cmd if not cmd.is_empty() else "the next in line"})


# Laser hits count men out as live rounds would: the same calls.
func _on_miles_hit(u: SimUnit, men: int, _source: SimUnit) -> void:
	if u.side == side:
		_note_hurt(u, men / maxf(u.template.strength, 1.0))


# The fighting strength before this frame's first loss, [param share] lost just now.
func _note_hurt(u: SimUnit, share: float) -> void:
	if not _hurt.has(u):
		_hurt[u] = minf(u.fighting_ratio() + share, 1.0)


func _on_vehicle_damaged(u: SimUnit, v: SimVehicle, source: SimUnit) -> void:
	if v.state == SimVehicle.State.DESTROYED:
		_on_vehicle_lost(u, v, source)


func _on_vehicle_lost(u: SimUnit, v: SimVehicle, _source: SimUnit) -> void:
	if u.side == side:
		var counts: Dictionary = _lost.get_or_add(u, {})
		counts[v.data.title] = counts.get(v.data.title, 0) + 1


# "Down to half strength." as [param before] to [param now] falls through a band; ineffective.
func _strength_call(u: SimUnit, before: float, now: float) -> void:
	if before >= INEFFECTIVE and now < INEFFECTIVE:
		say(u, "COMBAT_INEFFECTIVE")
		return
	var crossed := -1.0
	for band: float in STRENGTH_BANDS:
		if before >= band and now < band:
			crossed = band  # the lowest one: the bands go down
	if crossed > 0.0:
		say(u, "STRENGTH_REPORT", {"strength": STRENGTH_BANDS[crossed]}, str(crossed))


# Reported by the nearest playable friendly that can see it; nobody seeing it, no report.
func _on_out_of_action(u: SimUnit, surrendered: bool) -> void:
	var best: SimUnit = null
	for obs in _world.active_on(side):
		if obs == u or not obs.playable or not _world.los.can_see(obs, u):
			continue
		if (
			best == null
			or obs.position_m.distance_to(u.position_m) < best.position_m.distance_to(u.position_m)
		):
			best = obs
	var ours := u.side == side
	var event := ""
	if surrendered:
		event = "FRIENDLY_SURRENDERED" if ours else "ENEMY_SURRENDERED"
	else:
		event = "FRIENDLY_DOWN" if ours else "ENEMY_DESTROYED"
	say(best, event, {"target": u.callsign if ours else _enemy_name(u)})


func _on_morale(u: SimUnit, before: SimUnit.MoraleState, now: SimUnit.MoraleState) -> void:
	if now == SimUnit.MoraleState.BROKEN:
		say(u, "BROKEN")
	elif now == SimUnit.MoraleState.SHAKEN and before == SimUnit.MoraleState.STEADY:
		say(u, "SHAKEN")


func _on_ammo(u: SimUnit, t: Ammo.Type, level: SimUnit.Level) -> void:
	if _worse("%s:ammo%d" % [u.id, t], level):
		say(u, "AMMO_LOW" if level == SimUnit.Level.LOW else "AMMO_CRITICAL")


func _on_fuel(u: SimUnit, level: SimUnit.Level) -> void:
	if _worse("%s:fuel" % u.id, level):
		say(u, "FUEL_LOW" if level == SimUnit.Level.LOW else "FUEL_CRITICAL")


func _on_resupply(supplier: SimUnit, receiver: SimUnit, fuel: bool) -> void:
	_gather(supplier, "REFUEL_STARTED" if fuel else "RESUPPLY_STARTED", receiver)


func _on_resupply_done(supplier: SimUnit, receiver: SimUnit, fuel: bool) -> void:
	# cut short (moved off, knocked out) is not done; a supplier running dry says so itself
	if receiver.is_active() and not SupplySystem.needs(receiver, fuel):
		_gather(supplier, "REFUEL_FINISHED" if fuel else "RESUPPLY_FINISHED", receiver)


func _gather(supplier: SimUnit, event: String, receiver: SimUnit) -> void:
	var key := "%s:%s" % [supplier.id, event]
	if not _supply.has(key):
		_supply[key] = [supplier, event, PackedStringArray()]
	var names: PackedStringArray = _supply[key][2]
	names.append(receiver.callsign)
	_supply[key][2] = names


func _on_shot(m: FireMission, round_index: int) -> void:
	if round_index == 0:
		say(m.unit, "ROUNDS_SHOT")


func _on_impact(m: FireMission, _at: Vector2) -> void:
	if not _impacts.has(m):
		_impacts[m] = true
		say(m.unit, "ROUNDS_IMPACT")


func _on_assessed(obs: SimUnit, m: FireMission) -> void:
	_impacts.erase(m)
	var assessment := "No effect observed."
	if m.casualties >= 5:
		assessment = "Good effect on target."
	elif m.casualties > 0:
		assessment = "Light damage on target."
	var grid := _reports.grid_words(m.target_m)
	say(obs, "BATTLE_DAMAGE_ASSESSMENT", {"assessment": assessment, "grid": grid})


func _on_engineer_done(task: EngineerTask) -> void:
	if not task.succeeded:
		say(task.unit, "ENGINEER_FAILED")
		return
	var kind: String = EngineerTask.Kind.keys()[task.kind]
	say(task.unit, "ENGINEER_DONE_" + kind)


func _on_hazard(u: SimUnit, _before: SimUnit.Hazard, now: SimUnit.Hazard) -> void:
	if now == SimUnit.Hazard.NONE:
		say(u, "UNDERWAY_AGAIN")
	else:
		var hazard: String = SimUnit.Hazard.keys()[now]
		say(u, hazard)


## Some active unit of the side other than [param except] sees [param t].
func _seen_by_another(t: SimUnit, except: SimUnit) -> bool:
	for u in _world.active_on(side):
		if u != except and _world.spotting.sees(u, t):
			return true
	return false


# Designated enemies by designation, others by description; friendlies by callsign.
func _enemy_name(t: SimUnit) -> String:
	if t.side == side or _reports.designated.has(t):
		return t.callsign
	return UnitReports.sentence(_reports.describe(t))


func _first(key: String) -> bool:
	if _engaged.has(key):
		return false
	_engaged[key] = true
	return true


# Level got worse than last reported (resupply raising it back is not news).
func _worse(key: String, level: SimUnit.Level) -> bool:
	var before: SimUnit.Level = _levels.get(key, SimUnit.Level.OK)
	_levels[key] = level
	return level > before and level != SimUnit.Level.OK


func _pick(options: Array[String]) -> String:
	return options[rng.randi_range(0, options.size() - 1)]

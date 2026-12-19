class_name ArtillerySystem
extends SimSystem
## Fire missions: rounds leave the tubes one by one, fly, land with some scatter and take
## effect; then an observer near the target reports what happened.
##
## HE causes casualties among soldiers on foot of every unit (either side) near each impact and
## may hit their vehicles ([method VehicleDamage.blast]); smoke makes a cloud that blocks sight;
## illumination lights the area at night.

## Seconds a round flies.
const MORTAR_FLIGHT_S := 15.0
const ARTILLERY_FLIGHT_S := 25.0
## "Splash" is called this long before the first round lands.
const SPLASH_WARNING_S := 5.0
## Random ranges (min, max) in seconds: before the first shot, between shots, before the report.
const SHOT_DELAY_S := Vector2(2.0, 5.0)
const ROUND_INTERVAL_S := Vector2(0.5, 2.0)
const REPORT_DELAY_S := Vector2(3.0, 8.0)
## Standard deviation of where rounds land, metres.
const MORTAR_SCATTER_M := 30.0
const ARTILLERY_SCATTER_M := 50.0
## HE effect: radius, and casualties among soldiers on foot in the open at the point of impact.
const BLAST_RADIUS_M := 50.0
const MORTAR_CASUALTIES := 2.0
const ARTILLERY_CASUALTIES := 4.0
## Smoke and illumination per round: radius and seconds.
const SMOKE_RADIUS_M := 75.0
const SMOKE_S := 150.0
const ILLUM_RADIUS_M := 500.0
const ILLUM_S := 60.0


## A damage report waiting to be sent.
class Report:
	extends RefCounted
	var due_s: float
	var observer: SimUnit
	var mission: FireMission


## Missions with rounds still to land.
var missions: Array[FireMission] = []
var _reports: Array[Report] = []


## Start a mission of [param rounds] of [param ammo] from [param u] at [param target_m]; false
## when it has too few rounds.
func request(world: SimWorld, u: SimUnit, target_m: Vector2, ammo: Ammo.Type, rounds: int) -> bool:
	rounds = maxi(rounds, 1)
	if u.ammo.get(ammo, 0) < rounds:
		return false
	SupplySystem.change_ammo(world, u, ammo, -rounds)
	var m := FireMission.new()
	m.unit = u
	m.target_m = target_m
	m.ammo = ammo
	m.rounds = rounds
	m.started_s = world.time_s
	m.flight_s = MORTAR_FLIGHT_S if _is_mortar(ammo) else ARTILLERY_FLIGHT_S
	var t := world.rng.randf_range(SHOT_DELAY_S.x, SHOT_DELAY_S.y)
	for i in rounds:
		m.shot_times_s.append(t)
		t += world.rng.randf_range(ROUND_INTERVAL_S.x, ROUND_INTERVAL_S.y)
	missions.append(m)
	world.events.fire_mission_confirmed.emit(m)
	return true


func tick(world: SimWorld, _dt: float) -> void:
	for m: FireMission in missions.duplicate():
		if not m.unit.is_active():
			m.rounds = m.shot  # destroyed or surrendered: rounds in the air still land
		var el := world.time_s - m.started_s
		while m.shot < m.rounds and el >= m.shot_times_s[m.shot]:
			world.events.rounds_shot.emit(m, m.shot)
			m.shot += 1
		if not m.splash_called and el >= m.shot_times_s[0] + m.flight_s - SPLASH_WARNING_S:
			m.splash_called = true
			world.events.rounds_splash.emit(m)
		while m.landed < m.shot and el >= m.shot_times_s[m.landed] + m.flight_s:
			_impact(world, m)
			m.landed += 1
		if m.landed == m.rounds:
			missions.erase(m)
			if m.landed > 0:
				_schedule_report(world, m)
	for r: Report in _reports.duplicate():
		if world.time_s >= r.due_s:
			_reports.erase(r)
			world.events.damage_assessed.emit(r.observer, r.mission)


func _impact(world: SimWorld, m: FireMission) -> void:
	var scatter := MORTAR_SCATTER_M if _is_mortar(m.ammo) else ARTILLERY_SCATTER_M
	var at := m.target_m + Vector2(world.rng.randfn(0.0, scatter), world.rng.randfn(0.0, scatter))
	at = at.clamp(Vector2.ZERO, world.terrain.size_m())
	world.events.round_impact.emit(m, at)
	match m.ammo:
		Ammo.Type.MORTAR_SMOKE, Ammo.Type.ARTILLERY_SMOKE:
			world.add_zone(
				SimZone.new(
					SimZone.Kind.SMOKE, at, SMOKE_RADIUS_M, m.unit.side, world.time_s + SMOKE_S
				)
			)
			world.spotting.refresh_all()
		Ammo.Type.MORTAR_ILLUM, Ammo.Type.ARTILLERY_ILLUM:
			world.add_zone(
				SimZone.new(
					SimZone.Kind.ILLUMINATION,
					at,
					ILLUM_RADIUS_M,
					m.unit.side,
					world.time_s + ILLUM_S
				)
			)
			world.spotting.refresh_all()
		_:
			_blast(world, m, at)


func _blast(world: SimWorld, m: FireMission, at: Vector2) -> void:
	var base := MORTAR_CASUALTIES if _is_mortar(m.ammo) else ARTILLERY_CASUALTIES
	for u in world.units:
		var d := u.position_m.distance_to(at)
		if not u.is_alive() or d > BLAST_RADIUS_M:
			continue
		var falloff := 1.0 - d / BLAST_RADIUS_M
		var brush := world.terrain.area_brush_at(u.position_m)
		var cover := 1.0 - (clampf(brush.cover_reduction, 0.0, 1.0) if brush else 0.0)
		var expected := base * falloff * cover * (0.5 if CombatSystem.is_dug_in(u) else 1.0)
		u.last_hit_s = world.time_s
		var loss := 0
		if not m.unit.miles:  # an umpire's call has no splinters: MILES counts men below
			var before := u.strength
			VehicleDamage.blast(world, u, falloff, SimEvents.Cause.ARTILLERY, m.unit)
			loss = roundi(before - u.strength)
		var team := Loadout.team_on_foot(u, world.rng)
		if team or m.unit.miles:
			var n := Casualties.roll(world, expected)
			loss += Casualties.apply(world, u, n, SimEvents.Cause.ARTILLERY, m.unit, team)
		if loss > 0:
			m.casualties += loss
			m.units_hit[u.id] = true


# The report comes from the nearest unit of the firing side, other than the guns, that can see the
# target point; none when nobody can.
func _schedule_report(world: SimWorld, m: FireMission) -> void:
	var best: SimUnit = null
	for u in world.active_on(m.unit.side):
		var d := u.position_m.distance_to(m.target_m)
		if u == m.unit or d > Sights.reach_m(u, 1.0):  # bursts are seen by night as well
			continue
		var eye := Sights.height_m(u, world.effects.los_attacker_eye_h_m)
		if world.los.trace(u.position_m, m.target_m, eye) >= LineOfSight.ATTEN_BLOCKS:
			continue
		if best == null or d < best.position_m.distance_to(m.target_m):
			best = u
	if best:
		var r := Report.new()
		r.due_s = world.time_s + world.rng.randf_range(REPORT_DELAY_S.x, REPORT_DELAY_S.y)
		r.observer = best
		r.mission = m
		_reports.append(r)


static func _is_mortar(t: Ammo.Type) -> bool:
	return t >= Ammo.Type.MORTAR_AP and t <= Ammo.Type.MORTAR_ILLUM

extends GdUnitTestSuite
## A side's commander running the units nobody else runs, on the shared test map (river
## x 900-1100 with a bridge at y 1000, woods x 200-400 / y 200-400).

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()
var w: SimWorld
var scenario: ScenarioData
var intent: CommanderIntent


func before_test() -> void:
	w = fx.world()
	scenario = ScenarioData.new()
	scenario.difficulty = ScenarioData.Difficulty.HARD
	intent = CommanderIntent.new()
	intent.side = Stance.Side.ENEMY
	scenario.commanders.append(intent)


func _enemy(pos: Vector2, template := Fixture.infantry(), stay_put := true) -> SimUnit:
	var u := fx.add(w, template, pos, Stance.Side.ENEMY)
	u.stay_put = stay_put
	_place(u)
	return u


func _player(pos: Vector2) -> SimUnit:
	var u := fx.add(w, Fixture.infantry(), pos)
	u.callsign = "ALPHA"
	u.playable = true
	_place(u)
	return u


func _place(u: SimUnit) -> void:
	var p := PlacedUnit.new()
	p.id = u.id
	scenario.units.append(p)


func _area(kind: IntentArea.Kind, at: Vector2, radius := 150.0) -> void:
	var a := IntentArea.new()
	a.kind = kind
	a.center_m = at
	a.radius_m = radius
	intent.areas.append(a)


func _mission() -> Mission:
	return Mission.new(w, scenario, Content.voice_lines(), 3)


func _enemy_commander(m: Mission) -> Commander:
	return m.commanders[Stance.Side.ENEMY]


func test_defenders_that_stay_put_dig_in_where_placed() -> void:
	var u := _enemy(Vector2(1500, 500))
	var m := _mission()
	Fixture.run(w, 30.0)
	assert_int(_enemy_commander(m).job_of(u)).is_equal(Commander.Job.HOLD)
	assert_int(u.posture).is_equal(SimUnit.Posture.DEFEND)
	assert_vector(u.position_m).is_equal(Vector2(1500, 500))
	assert_int(u.combat_mode).is_equal(Stance.CombatMode.OPEN_FIRE)


func test_free_defenders_take_cover_and_spring_an_ambush() -> void:
	var u := _enemy(Vector2(480, 300), Fixture.infantry(), false)
	var alpha := _player(Vector2(480, 1600))
	var m := _mission()
	Fixture.run(w, 120.0)
	assert_float(Ground.concealment(w, u.position_m)).is_greater(0.0)
	assert_int(u.combat_mode).is_equal(Stance.CombatMode.DO_NOT_FIRE_UNLESS_FIRED_UPON)
	alpha.position_m = Vector2(300, 600)
	Fixture.run(w, 5.0)
	assert_int(u.combat_mode).is_equal(Stance.CombatMode.OPEN_FIRE)
	assert_bool(_enemy_commander(m).runs(u)).is_true()


func test_attack_takes_the_area_with_support_and_assault() -> void:
	intent.posture = CommanderIntent.Posture.ATTACK
	_area(IntentArea.Kind.TAKE, Vector2(1500, 300))
	var gun := Fixture.tanks()
	gun.range_m = 2000.0
	var support := _enemy(Vector2(1500, 1800), gun)
	var a := _enemy(Vector2(1450, 1850))
	var b := _enemy(Vector2(1550, 1850))
	var m := _mission()
	var c := _enemy_commander(m)
	Fixture.run(w, 10.0)
	assert_int(c.job_of(support)).is_equal(Commander.Job.OVERWATCH)
	assert_int(c.job_of(a)).is_in([Commander.Job.FLANK, Commander.Job.ASSAULT])
	Fixture.run(w, 1800.0)
	var inside := [a, b].filter(
		func(u: SimUnit) -> bool: return u.position_m.distance_to(Vector2(1500, 300)) < 160.0
	)
	assert_int(inside.size()).is_greater(0)
	assert_int(c.job_of(a)).is_equal(Commander.Job.HOLD)  # taken, now held


func test_delay_falls_back_when_the_enemy_closes() -> void:
	intent.posture = CommanderIntent.Posture.DELAY
	_area(IntentArea.Kind.FALL_BACK, Vector2(1700, 700))
	var u := _enemy(Vector2(1300, 1000))
	var alpha := _player(Vector2(1300, 1800))
	var m := _mission()
	Fixture.run(w, 20.0)
	assert_int(_enemy_commander(m).job_of(u)).is_equal(Commander.Job.HOLD)
	alpha.position_m = Vector2(1300, 1500)
	Fixture.run(w, 20.0)
	assert_int(_enemy_commander(m).job_of(u)).is_equal(Commander.Job.FALL_BACK)


func test_guns_fire_on_what_the_side_sees_but_not_danger_close() -> void:
	var gun := _enemy(Vector2(1800, 200), Fixture.mortar())
	_enemy(Vector2(1500, 500))
	var alpha := _player(Vector2(1500, 1400))
	var m := _mission()
	Fixture.run(w, 10.0)
	var fired := w.artillery.missions.filter(func(f: FireMission) -> bool: return f.unit == gun)
	assert_int(fired.size()).is_equal(1)
	assert_vector((fired[0] as FireMission).target_m).is_equal(alpha.position_m)
	w.artillery.missions.clear()
	alpha.position_m = Vector2(1500, 650)
	Fixture.run(w, 30.0)
	(
		assert_bool(w.artillery.missions.any(func(f: FireMission) -> bool: return f.unit == gun))
		. is_false()
	)
	assert_bool(m.commanders[Stance.Side.FRIEND].runs(alpha)).is_false()


func test_control_modes_and_trigger_functions() -> void:
	var tasks_only := _enemy(Vector2(1500, 500))
	tasks_only.control = PlacedUnit.RunBy.TASKS_ONLY
	var scripted := _enemy(Vector2(1600, 500))
	scripted.control = PlacedUnit.RunBy.COMMANDER
	var move := MoveTask.new()
	move.unit_index = 1
	move.position_m = Vector2(1600, 1500)
	scenario.tasks.append(move)
	var t := ScenarioTrigger.new()
	t.id = "go"
	t.condition_expr = "return time() > 20"
	t.on_activate_expr = (
		'setPosture("enemy", "attack")\n'
		+ 'addCommanderArea("ENEMY", "take", pos(1500, 1500), 150)\n'
		+ "unit(%s).giveToCommander()" % JSON.stringify(tasks_only.id)
	)
	scenario.triggers.append(t)
	var m := _mission()
	assert_array(Array(m.triggers.problems)).is_empty()
	var c := _enemy_commander(m)
	Fixture.run(w, 10.0)
	assert_bool(c.runs(tasks_only)).is_false()
	assert_bool(c.runs(scripted)).is_true()
	assert_bool(scripted.mover.has_destination()).is_false()  # its task is ignored
	Fixture.run(w, 20.0)
	assert_int(c.intent.posture).is_equal(CommanderIntent.Posture.ATTACK)
	assert_bool(c.runs(tasks_only)).is_true()
	assert_bool(tasks_only.mover.has_destination()).is_true()
	var as_script := m.triggers.host.unit_object(tasks_only)
	assert_bool(as_script.method(null, "takeFromCommander", [])).is_true()
	Fixture.run(w, 10.0)
	assert_bool(c.runs(tasks_only)).is_false()
	assert_bool(tasks_only.mover.has_destination()).is_false()
	assert_int(scenario.commander_for(Stance.Side.ENEMY).posture).is_equal(
		CommanderIntent.Posture.DEFEND
	)  # the scenario data is not changed


func test_free_defenders_share_the_hold_areas() -> void:
	_area(IntentArea.Kind.HOLD, Vector2(1500, 300))
	_area(IntentArea.Kind.HOLD, Vector2(1500, 1700))
	var units: Array[SimUnit] = []
	for i in 4:
		units.append(_enemy(Vector2(1400 + i * 50, 400), Fixture.infantry(), false))
	var m := _mission()
	Fixture.run(w, 1500.0)
	var south := units.filter(
		func(u: SimUnit) -> bool: return u.position_m.distance_to(Vector2(1500, 1700)) < 300.0
	)
	assert_int(south.size()).is_equal(2)
	assert_object(m).is_not_null()


func test_reserve_joins_when_the_assault_is_worn() -> void:
	intent.posture = CommanderIntent.Posture.ATTACK
	_area(IntentArea.Kind.TAKE, Vector2(1500, 300))
	var units: Array[SimUnit] = []
	for i in 4:
		units.append(_enemy(Vector2(1400 + i * 50, 1800)))
	var m := _mission()
	var c := _enemy_commander(m)
	Fixture.run(w, 10.0)
	var reserve: Array = units.filter(
		func(u: SimUnit) -> bool: return c.job_of(u) == Commander.Job.RESERVE
	)
	assert_int(reserve.size()).is_equal(1)
	for u in units:
		if c.job_of(u) in [Commander.Job.FLANK, Commander.Job.ASSAULT]:
			u.strength = u.template.strength * 0.5
	Fixture.run(w, 10.0)
	assert_int(c.job_of(reserve[0] as SimUnit)).is_in([Commander.Job.FLANK, Commander.Job.ASSAULT])


func test_worn_delayers_hold_against_far_enemies() -> void:
	intent.posture = CommanderIntent.Posture.DELAY
	_area(IntentArea.Kind.FALL_BACK, Vector2(1700, 300))
	var u := _enemy(Vector2(1300, 600))
	u.strength = u.template.strength * 0.4
	_player(Vector2(1300, 1900))  # seen at 1300 m: beyond twice the 600 m withdraw distance
	var m := _mission()
	var c := _enemy_commander(m)
	Fixture.run(w, 20.0)
	assert_int(c.job_of(u)).is_equal(Commander.Job.HOLD)


func test_defending_engineers_mine_the_approach() -> void:
	var engr := _enemy(Vector2(1500, 500), Fixture.engineers(), false)
	var alpha := _player(Vector2(1500, 1700))
	alpha.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var m := _mission()
	Fixture.run(w, 300.0)
	assert_object(m).is_not_null()
	var fields := w.zones_of(SimZone.Kind.MINEFIELD)
	assert_int(fields.size()).is_greater_equal(1)
	assert_int(fields[0].side).is_equal(Stance.Side.ENEMY)
	assert_float(fields[0].centre_m.distance_to(alpha.position_m)).is_less(
		Vector2(1500, 500).distance_to(alpha.position_m)
	)
	assert_bool(fields[0].known_to(Stance.Side.FRIEND)).is_false()
	assert_int(engr.ammo[Ammo.Type.ENGINEER_MINE]).is_less(2)

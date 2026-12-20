extends GdUnitTestSuite
## Scenario task chains run by non-player units.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()
var w: SimWorld
var scenario: ScenarioData
var unit: SimUnit


func before_test() -> void:
	w = fx.world()
	scenario = ScenarioData.new()
	unit = fx.add(w, Fixture.infantry(), Vector2(100, 1500), Stance.Side.ENEMY)
	var p := PlacedUnit.new()
	p.id = unit.id
	scenario.units.append(p)


## Append [param task] for unit 0, linked after the previous one.
func _task(task: ScenarioTask, pos := Vector2.ZERO) -> ScenarioTask:
	task.unit_index = 0
	task.position_m = pos
	var n := scenario.tasks.size()
	if n > 0:
		task.prev_index = n - 1
		scenario.tasks[n - 1].next_index = n
	scenario.tasks.append(task)
	return task


func _mission() -> Mission:
	return Mission.new(w, scenario, Content.voice_lines(), 3)


func test_chains_follow_links_and_skip_unknown_tasks() -> void:
	var tasks: Array[ScenarioTask] = []
	for i in 5:
		var t := MoveTask.new() if i != 2 else ScenarioTask.new()
		if i == 2:
			t.unknown_data = {"type": "future"}
		t.unit_index = 0 if i != 3 else 1
		tasks.append(t)
	# unit 0: 4 -> 0 -> 2 (unknown) -> 1
	tasks[4].next_index = 0
	tasks[0].prev_index = 4
	tasks[0].next_index = 2
	tasks[2].prev_index = 0
	tasks[2].next_index = 1
	tasks[1].prev_index = 2
	var chain := TaskSystem.chain_for(tasks, 0)
	assert_array(chain).is_equal([tasks[4], tasks[0], tasks[1]])
	assert_array(TaskSystem.chain_for(tasks, 1)).is_equal([tasks[3]])
	tasks[4].prev_index = 1  # loop: no head
	tasks[1].next_index = 4
	assert_int(TaskSystem.chain_for(tasks, 0).size()).is_equal(3)


func test_move_wait_then_set_combat_mode() -> void:
	_task(MoveTask.new(), Vector2(600, 1500))
	var wait := WaitTask.new()
	wait.duration_s = 20.0
	_task(wait)
	var mode := SetCombatModeTask.new()
	mode.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	_task(mode)
	var m := _mission()
	var r := m.tasks.runner_for(unit)
	Fixture.run(w, 1.0)
	assert_bool(unit.mover.has_destination()).is_true()
	for i in 600:
		w.step()
		if r.current == 1:
			break
	assert_float(unit.position_m.distance_to(Vector2(600, 1500))).is_less(TaskRunner.ARRIVE_M + 1)
	Fixture.run(w, 10.0)
	assert_int(unit.combat_mode).is_equal(Stance.CombatMode.OPEN_FIRE)
	Fixture.run(w, 11.0)
	assert_int(unit.combat_mode).is_equal(Stance.CombatMode.FORCED_HOLD_FIRE)
	assert_bool(r.is_done()).is_true()


func test_tasks_held_by_a_trigger_wait_for_it() -> void:
	var mode := SetCombatModeTask.new()
	mode.combat_mode = Stance.CombatMode.DO_NOT_FIRE_UNLESS_FIRED_UPON
	_task(mode)
	var t := ScenarioTrigger.new()
	t.id = "go"
	t.condition_expr = "return go"
	scenario.mission_script = "let go = false"
	t.synced_tasks = [0]
	scenario.triggers.append(t)
	var m := _mission()
	Fixture.run(w, 5.0)
	assert_int(unit.combat_mode).is_equal(Stance.CombatMode.OPEN_FIRE)
	m.triggers.globals["go"] = true
	Fixture.run(w, 1.0)
	assert_int(unit.combat_mode).is_equal(Stance.CombatMode.DO_NOT_FIRE_UNLESS_FIRED_UPON)


func test_patrol_walks_one_lap_when_more_follows_and_loops_when_last() -> void:
	var lap := PatrolTask.new()
	lap.radius_m = 60.0
	_task(lap, Vector2(400, 1500))
	var last := PatrolTask.new()
	last.radius_m = 60.0
	_task(last, Vector2(700, 1500))
	var m := _mission()
	var r := m.tasks.runner_for(unit)
	var left_first := -1.0
	for i in 3000:
		w.step()
		if r.current == 1 and left_first < 0.0:
			left_first = w.time_s
	assert_float(left_first).is_greater(0.0)
	assert_int(r.current).is_equal(1)  # still patrolling the last one
	assert_float(unit.position_m.distance_to(Vector2(700, 1500))).is_less(100.0)


func test_move_resumes_after_falling_back_broken() -> void:
	_task(MoveTask.new(), Vector2(600, 1500))
	var m := _mission()
	var r := m.tasks.runner_for(unit)
	Fixture.run(w, 5.0)
	unit.morale = 0.1
	var away := Vector2(150, 1800)
	w.movement.plan(w, unit, away, PathGrid.Route.SHORTEST, false)
	Fixture.run(w, 30.0)
	assert_float(unit.mover.destination_m.distance_to(away)).is_less(1.0)
	unit.morale = 1.0
	for i in 1000:
		w.step()
		if r.is_done():
			break
	assert_bool(r.is_done()).is_true()
	assert_float(unit.position_m.distance_to(Vector2(600, 1500))).is_less(TaskRunner.ARRIVE_M + 1)


func test_player_orders_are_not_overridden() -> void:
	unit.playable = true
	_task(MoveTask.new(), Vector2(600, 1500))
	var m := _mission()
	Fixture.run(w, 2.0)
	var elsewhere := Vector2(100, 1900)
	w.orders.move(unit, elsewhere)
	Fixture.run(w, 30.0)
	assert_float(unit.mover.destination_m.distance_to(elsewhere)).is_less(1.0)
	assert_bool(m.tasks.runner_for(unit).is_done()).is_false()


func test_a_held_back_units_tasks_start_when_it_joins() -> void:
	w.units.erase(unit)
	w.waiting.append(unit)
	var wait := WaitTask.new()
	wait.duration_s = 20.0
	_task(wait)
	var mode := SetCombatModeTask.new()
	mode.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	_task(mode)
	# gdlint: ignore=unused-variable
	var m := _mission()  # kept so the mission is not freed
	Fixture.run(w, 30.0)
	assert_bool(w.join(unit.id)).is_true()
	Fixture.run(w, 10.0)
	assert_int(unit.combat_mode).is_equal(Stance.CombatMode.OPEN_FIRE)
	Fixture.run(w, 11.0)
	assert_int(unit.combat_mode).is_equal(Stance.CombatMode.FORCED_HOLD_FIRE)

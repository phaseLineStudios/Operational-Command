extends GdUnitTestSuite
## Unit selection: slots, points and the supply pools.


func _unit(id: String, role: String, cost: int) -> UnitData:
	var u := UnitData.new()
	u.id = id
	u.role = role
	u.cost = cost
	u.strength = 30
	u.ammo_caps = {Ammo.Type.SMALL_ARMS: 100}
	u.throughput = {"fuel": 5.0}
	return u


func _plan(states: Dictionary[String, UnitState] = {}) -> DeploymentPlan:
	var d := Deployment.new()
	d.unit_points = 100
	for key: String in ["A", "B"]:
		var s := UnitSlot.new()
		s.key = key
		s.allowed_roles = ["INF"]
		d.slots.append(s)
	d.repair_points = 5
	d.ammo_pools = {Ammo.Type.SMALL_ARMS: 50}
	d.replacement_pool = 10
	var recruits: Array[UnitData] = [
		_unit("inf1", "INF", 60), _unit("inf2", "INF", 30), _unit("tank", "ARMOR", 10)
	]
	return DeploymentPlan.new(d, recruits, states)


func test_slots_take_their_roles_within_the_points() -> void:
	var p := _plan()
	assert_bool(p.assign("A", "tank")).is_false()
	assert_bool(p.assign("A", "inf1")).is_true()
	assert_bool(p.assign("A", "inf2")).is_false()
	assert_bool(p.assign("B", "inf2")).is_true()
	assert_int(p.points_left()).is_equal(10)
	assert_bool(p.complete()).is_true()
	assert_dict(p.logistics()).is_equal({"fuel": 10.0})
	p.unassign("A")
	assert_bool(p.assign("A", "inf2")).is_true()
	assert_dict(p.assignments).is_equal({"A": "inf2"})


func test_points_run_out() -> void:
	var p := _plan()
	var poor := Deployment.new()
	poor.unit_points = 50
	poor.slots = p.deployment.slots
	p.deployment = poor
	assert_bool(p.assign("A", "inf1")).is_false()


func test_a_destroyed_unit_is_rebuilt_before_it_deploys() -> void:
	var dead := UnitState.new()
	var p := _plan({"inf1": dead})
	assert_bool(p.assign("A", "inf1")).is_false()
	assert_int(p.reinforce("inf1", 25)).is_equal(10)
	assert_int(p.replacement_pool).is_equal(0)
	assert_bool(p.assign("A", "inf1")).is_true()
	p.reset_replacements("inf1")
	assert_int(p.replacement_pool).is_equal(10)
	assert_str(p.slot_of("inf1")).is_empty()
	assert_float(p.states["inf1"].strength).is_equal(0.0)
	assert_float(dead.strength).is_equal(0.0)


func test_resupply_spends_the_pools_and_reset_gives_it_back() -> void:
	var worn := UnitState.new()
	worn.strength = 30
	worn.ammo = {Ammo.Type.SMALL_ARMS: 40}
	var p := _plan({"inf1": worn})
	p.resupply("inf1", {Ammo.Type.SMALL_ARMS: 100})
	assert_int(p.states["inf1"].ammo[Ammo.Type.SMALL_ARMS]).is_equal(90)
	assert_int(p.ammo_pools[Ammo.Type.SMALL_ARMS]).is_equal(0)
	assert_dict(p.changed_states()).contains_keys(["inf1"])
	p.reset_supply("inf1")
	assert_int(p.ammo_pools[Ammo.Type.SMALL_ARMS]).is_equal(50)
	assert_int(p.states["inf1"].ammo[Ammo.Type.SMALL_ARMS]).is_equal(40)
	assert_int(worn.ammo[Ammo.Type.SMALL_ARMS]).is_equal(40)


func _tank_plan(s: UnitState) -> DeploymentPlan:
	var d := Deployment.new()
	d.repair_points = 5
	d.replacement_pool = 2
	var tanks := Content.unit("us_m60a3_tank_plt_1983")  # four M60A3, crew of 4
	var recruits: Array[UnitData] = [tanks]
	return DeploymentPlan.new(d, recruits, {tanks.id: s})


func test_repair_points_fix_damaged_and_replace_lost_vehicles() -> void:
	var s := UnitState.new()
	s.vehicles.assign(["DESTROYED", "IMMOBILISED", "WEAPONS_OUT", "WORKING"])
	s.crews.assign([0, 4, 4, 4])
	s.spare = 2  # the wrecked tank's survivors
	s.strength = 14
	var p := _tank_plan(s)
	var id := "us_m60a3_tank_plt_1983"
	assert_int(p.repair(id)).is_equal(2)
	assert_int(p.repair_points).is_equal(3)
	assert_int(p.replace(id)).is_equal(1)  # 3 points; crew: 2 spare and 2 from the pool
	var now := p.states[id]
	assert_array(now.vehicles).is_equal(["WORKING", "WORKING", "WORKING", "WORKING"])
	assert_array(now.crews).is_equal([4, 4, 4, 4])
	assert_int(p.repair_points).is_equal(0)
	assert_int(p.replacement_pool).is_equal(0)
	assert_int(now.spare).is_equal(0)
	assert_float(now.strength).is_equal(16.0)
	p.reset_supply(id)
	assert_int(p.repair_points).is_equal(5)
	assert_int(p.replacement_pool).is_equal(2)
	assert_array(p.states[id].vehicles).is_equal(s.vehicles)
	assert_int(p.states[id].spare).is_equal(2)
	assert_float(p.states[id].strength).is_equal(14.0)


func test_a_lost_vehicle_needs_points_and_a_crew() -> void:
	var s := UnitState.new()
	s.vehicles.assign(["DESTROYED", "DESTROYED", "WORKING", "WORKING"])
	s.crews.assign([0, 0, 4, 4])
	s.strength = 8
	var p := _tank_plan(s)
	assert_int(p.replace("us_m60a3_tank_plt_1983")).is_equal(0)  # 2 men, a crew is 4


func test_resetting_replacements_undoes_a_vehicle_they_crewed() -> void:
	var s := UnitState.new()
	s.vehicles.assign(["DESTROYED", "WORKING", "WORKING", "WORKING"])
	s.crews.assign([0, 4, 4, 4])
	s.strength = 12
	var p := _tank_plan(s)
	p.replacement_pool = 4
	var id := "us_m60a3_tank_plt_1983"
	assert_int(p.reinforce(id, 4)).is_equal(4)
	assert_int(p.replace(id)).is_equal(1)  # the 4 replacements crew it
	p.reset_replacements(id)
	assert_int(p.replacement_pool).is_equal(4)
	assert_int(p.repair_points).is_equal(5)
	assert_array(p.states[id].vehicles).is_equal(s.vehicles)
	assert_array(p.states[id].crews).is_equal(s.crews)
	assert_int(p.states[id].spare).is_equal(0)
	assert_float(p.states[id].strength).is_equal(12.0)

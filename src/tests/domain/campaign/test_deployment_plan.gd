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
	d.equipment_pool = 30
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
	worn.equipment = 0.5
	worn.ammo = {Ammo.Type.SMALL_ARMS: 40}
	var p := _plan({"inf1": worn})
	p.resupply("inf1", 100, {Ammo.Type.SMALL_ARMS: 100})
	assert_float(p.states["inf1"].equipment).is_equal_approx(0.8, 0.001)
	assert_int(p.equipment_pool).is_equal(0)
	assert_int(p.states["inf1"].ammo[Ammo.Type.SMALL_ARMS]).is_equal(90)
	assert_int(p.ammo_pools[Ammo.Type.SMALL_ARMS]).is_equal(0)
	assert_dict(p.changed_states()).contains_keys(["inf1"])
	p.reset_supply("inf1")
	assert_int(p.equipment_pool).is_equal(30)
	assert_int(p.ammo_pools[Ammo.Type.SMALL_ARMS]).is_equal(50)
	assert_int(p.states["inf1"].ammo[Ammo.Type.SMALL_ARMS]).is_equal(40)
	assert_int(worn.ammo[Ammo.Type.SMALL_ARMS]).is_equal(40)


func test_commit_and_reset_do_not_make_equipment() -> void:
	var worn := UnitState.new()
	worn.strength = 30
	worn.equipment = 0.535
	var p := _plan({"inf1": worn})
	for i in 3:
		p.resupply("inf1", 54, {})
		p.reset_supply("inf1")
	assert_int(p.equipment_pool).is_equal(30)
	p.resupply("inf1", 64, {})
	assert_int(p.equipment_pool).is_equal(20)
	assert_float(p.states["inf1"].equipment).is_equal_approx(0.635, 0.0001)

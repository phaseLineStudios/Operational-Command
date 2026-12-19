extends GdUnitTestSuite
## A unit's vehicles, teams and stores in a mission.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")


func _scouts() -> SimUnit:
	var placed := PlacedUnit.new()
	placed.id = "s"
	return SimUnit.create(placed, Content.unit("us_acr_scout_plt_1983"))


func test_a_unit_gets_its_vehicles_and_teams_with_teams_seated() -> void:
	var u := _scouts()
	assert_int(u.vehicles.size()).is_equal(6)
	assert_int(u.teams.size()).is_equal(4)
	assert_float(u.strength).is_equal(28.0)
	for team in u.teams:
		assert_str(team.vehicle.data.id).is_equal("m113a2")
	# 11 seats: all four teams of 3 fit, three in the first M113
	assert_int(Loadout.riders(u, u.vehicles[0]).size()).is_equal(3)
	assert_dict(u.ammo).is_equal(u.template.ammo_caps)


func test_losses_come_off_teams_first_then_crews() -> void:
	var u := _scouts()
	Loadout.lose_men(u, 13)
	for team in u.teams:
		assert_int(team.men).is_equal(0)
	assert_int(u.vehicles[5].crew).is_equal(3)
	assert_float(u.strength).is_equal(15.0)


func test_losses_spread_over_the_teams() -> void:
	var u := _scouts()  # four teams of 3
	Loadout.lose_men(u, 4)
	var left: Array[int] = []
	for team in u.teams:
		left.append(team.men)
	left.sort()
	assert_array(left).is_equal([2, 2, 2, 2])


func test_rounds_come_from_weapons_then_stores_and_refill_to_full() -> void:
	var u := _scouts()
	var atgm: int = u.ammo[Ammo.Type.ATGM]
	assert_int(Loadout.change_rounds(u, Ammo.Type.ATGM, -14)).is_equal(14)
	assert_int(u.vehicles[4].weapons[0].rounds).is_equal(0)
	assert_int(u.vehicles[5].weapons[0].rounds).is_equal(10)
	assert_int(Loadout.change_rounds(u, Ammo.Type.ATGM, 14)).is_equal(14)
	assert_int(u.ammo[Ammo.Type.ATGM]).is_equal(atgm)


func test_a_team_wiped_out_takes_its_rounds_with_it() -> void:
	var u := _scouts()
	var rockets: int = u.ammo[Ammo.Type.AT_ROCKET]
	u.teams[0].men = 0
	assert_int(u.ammo[Ammo.Type.AT_ROCKET]).is_equal(rockets - 2)
	assert_int(Loadout.change_rounds(u, Ammo.Type.AT_ROCKET, 10)).is_equal(0)  # all full


func test_a_unit_made_in_code_keeps_its_men_and_rounds() -> void:
	var t := UnitData.new()
	t.strength = 9
	t.ammo_caps = {Ammo.Type.SMALL_ARMS: 300}
	var u := SimUnit.create(PlacedUnit.new(), t)
	assert_float(u.strength).is_equal(9.0)
	assert_dict(u.ammo).is_equal({Ammo.Type.SMALL_ARMS: 300})
	assert_int(Loadout.change_rounds(u, Ammo.Type.SMALL_ARMS, -500)).is_equal(300)


func test_a_crew_bails_out_with_its_own_weapons() -> void:
	var u := _scouts()
	var itv := u.vehicles[5]  # M901 ITV: four crew, four M16A1
	itv.crew = 2
	Loadout.bail_out(u, itv)
	var crew := u.teams[u.teams.size() - 1]
	assert_int(crew.men).is_equal(2)
	assert_int(crew.weapons.size()).is_equal(1)
	assert_str(crew.weapons[0].data.id).is_equal("m16a1")
	assert_int(crew.weapons[0].count).is_equal(2)
	assert_int(crew.weapons[0].rounds).is_equal(420)


func test_men_cross_load_when_no_carrier_has_room_for_the_whole_team() -> void:
	var placed := PlacedUnit.new()
	placed.id = "pz"
	var u := SimUnit.create(placed, Content.unit("frg_pzgren_zug_marder_1983"))
	var lost := u.vehicles[0]  # four Marders, six seats each, a Gruppe of five in each
	lost.state = SimVehicle.State.IMMOBILISED
	Loadout.leave_immobilised(u)  # its Gruppe of 5 and crew of 3 get out
	assert_bool(Loadout.any_on_foot(u)).is_true()
	Loadout.mount(u)  # 3 free seats and 4 more on each of the three others
	assert_bool(Loadout.any_on_foot(u)).is_false()
	assert_float(u.speed_kph()).is_greater(UnitData.FOOT_KPH)


func test_vehicles_crews_and_teams_carry_into_the_next_mission() -> void:
	var u := _scouts()
	VehicleDamage.destroy(
		Fixture.new().world(), u, u.vehicles[1], SimEvents.Cause.DIRECT_FIRE, null
	)
	u.vehicles[4].state = SimVehicle.State.IMMOBILISED
	u.teams[0].men = 1
	var s := u.to_state()
	assert_str(s.vehicles[1]).is_equal(UnitState.DESTROYED)
	assert_str(s.vehicles[4]).is_equal(UnitState.IMMOBILISED)
	assert_int(s.teams[0]).is_equal(1)
	var again := SimUnit.create(PlacedUnit.new(), u.template, s)
	assert_int(again.vehicles[1].state).is_equal(SimVehicle.State.DESTROYED)
	assert_int(again.vehicles[4].state).is_equal(SimVehicle.State.IMMOBILISED)
	assert_float(again.strength).is_equal(u.strength)
	# survivors of the wreck refill empty crews first, then the teams
	assert_int(again.vehicles[1].crew).is_equal(0)
	assert_int(again.teams.size()).is_equal(u.template.teams.size())


func test_an_old_state_only_sets_the_men() -> void:
	var s := UnitState.new()
	s.strength = 20
	var u := SimUnit.create(PlacedUnit.new(), Content.unit("us_acr_scout_plt_1983"), s)
	assert_float(u.strength).is_equal(20.0)

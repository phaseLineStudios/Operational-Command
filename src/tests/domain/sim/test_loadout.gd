extends GdUnitTestSuite
## A unit's vehicles, teams and stores in a mission.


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


func test_rounds_come_from_weapons_then_stores_and_refill_to_full() -> void:
	var u := _scouts()
	var atgm: int = u.ammo[Ammo.Type.ATGM]
	assert_int(Loadout.change_rounds(u, Ammo.Type.ATGM, -14)).is_equal(14)
	assert_int(u.vehicles[4].weapons[0].rounds).is_equal(0)
	assert_int(u.vehicles[5].weapons[0].rounds).is_equal(10)
	assert_int(Loadout.change_rounds(u, Ammo.Type.ATGM, 14)).is_equal(14)
	assert_int(u.ammo[Ammo.Type.ATGM]).is_equal(atgm)


func test_a_unit_made_in_code_keeps_its_men_and_rounds() -> void:
	var t := UnitData.new()
	t.strength = 9
	t.ammo_caps = {Ammo.Type.SMALL_ARMS: 300}
	var u := SimUnit.create(PlacedUnit.new(), t)
	assert_float(u.strength).is_equal(9.0)
	assert_dict(u.ammo).is_equal({Ammo.Type.SMALL_ARMS: 300})
	assert_int(Loadout.change_rounds(u, Ammo.Type.SMALL_ARMS, -500)).is_equal(300)

extends GdUnitTestSuite

const UNITS_DIR := "res://data/units"
const LEGACY_DIR := "res://tests/data/legacy"


func _load(file: String, dir := UNITS_DIR) -> UnitData:
	var result := DataFile.read("%s/%s" % [dir, file], UnitData.migrator())
	assert_str(result.error).is_empty()
	var unit := UnitData.from_dict(result.reader)
	assert_array(result.reader.issues).is_empty()
	unit.resolve(Content.library())
	if dir == UNITS_DIR:
		assert_array(unit.problems).override_failure_message(file).is_empty()
	return unit


func _json_files(dir: String) -> PackedStringArray:
	return Array(DirAccess.get_files_at(dir)).filter(
		func(f: String) -> bool: return f.ends_with(".json")
	)


func test_every_unit_file_loads_and_round_trips() -> void:
	var files := _json_files(UNITS_DIR)
	assert_int(files.size()).is_greater(0)
	for file in files:
		var unit := _load(file)
		assert_str(unit.id).is_equal(file.get_basename())
		var reader := DictReader.new(unit.to_dict())
		var again := UnitData.from_dict(reader)
		assert_array(reader.issues).is_empty()
		assert_dict(again.to_dict()).is_equal(unit.to_dict())


func test_legacy_enum_indices_become_names() -> void:
	var tank := _load("us_11acr_a_trp_2plt_tank_m60a3.json", LEGACY_DIR)
	assert_int(tank.kind).is_equal(UnitData.Kind.ARMOR)
	assert_str(tank.to_dict()["kind"]).is_equal("ARMOR")


func test_symbol_modifiers_round_trip_by_name() -> void:
	var tank := _load("us_m60a3_tank_plt_1983.json")
	assert_int(tank.modifier_1).is_equal(UnitData.Modifier1.NONE)
	tank.modifier_1 = UnitData.Modifier1.HQ
	tank.modifier_2 = UnitData.Modifier2.AMPHIBIOUS
	var d := tank.to_dict()
	assert_str(d["modifier_2"]).is_equal("AMPHIBIOUS")
	var again := UnitData.from_dict(DictReader.new(d))
	assert_int(again.modifier_1).is_equal(UnitData.Modifier1.HQ)
	assert_int(again.modifier_2).is_equal(UnitData.Modifier2.AMPHIBIOUS)


func test_an_old_unit_keeps_its_soldiers_and_rounds() -> void:
	var scout := _load("scout_plt_1a111_acr.json", LEGACY_DIR)
	assert_array(scout.vehicles).is_empty()
	assert_int(scout.teams.size()).is_equal(1)
	assert_int(scout.strength).is_greater(0)
	assert_int(scout.strength).is_equal(scout.teams[0].men)
	assert_int(scout.ammo_caps.get(Ammo.Type.HEAVY_WEAPONS, 0)).is_greater(0)
	assert_int(scout.mobility).is_equal(Mobility.Profile.FOOT)
	assert_array(scout.problems).has_size(1)  # no weapons: free-text names can't be matched


func test_a_unit_adds_up_its_vehicles_and_teams() -> void:
	var scouts := _load("us_acr_scout_plt_1983.json")
	# 4 M113A2 (crew 2) + 2 M901 ITV (crew 4) + 4 scout teams of 3
	assert_int(scouts.strength).is_equal(4 * 2 + 2 * 4 + 4 * 3)
	assert_int(scouts.mobility).is_equal(Mobility.Profile.TRACKED)
	assert_float(scouts.range_m).is_equal(3750.0)
	assert_float(scouts.spot_m).is_equal(3750.0)
	assert_int(scouts.ammo_caps[Ammo.Type.ATGM]).is_equal(2 * 12)
	assert_int(scouts.ammo_caps[Ammo.Type.AT_ROCKET]).is_equal(4 * 2)


func test_a_wheeled_vehicle_makes_the_unit_wheeled_and_the_slowest_sets_the_speed() -> void:
	var trains := _load("us_acr_troop_trains_1983.json")
	assert_int(trains.mobility).is_equal(Mobility.Profile.WHEELED)
	assert_float(trains.speed_kph).is_equal(64.0)


func test_unknown_library_ids_are_problems() -> void:
	var u := UnitData.new()
	u.vehicles.append(UnitVehicle.new("no_such_vehicle", 2))
	var t := UnitTeam.new()
	t.weapons.append(WeaponMount.new("no_such_gun", 1, 10))
	u.teams.append(t)
	u.resolve(Content.library())
	assert_int(u.problems.size()).is_equal(2)
	assert_int(u.strength).is_equal(t.men)


func test_teams_must_fit_the_seats_of_vehicles_the_unit_has() -> void:
	var u := Content.fresh("units", "us_acr_scout_plt_1983") as UnitData
	u.vehicles[0].count = 1  # one M113A2: 11 seats for 12 scouts
	u.resolve(Content.library())
	assert_array(u.problems).has_size(1)
	u.vehicles.remove_at(0)
	u.resolve(Content.library())
	assert_array(u.problems).has_size(4)  # every scout team rides an M113A2 it lacks
	var trains := Content.fresh("units", "us_acr_troop_trains_1983") as UnitData
	trains.teams[0].men = 6  # two M548 have 6 seats, but a team of 6 fits in neither
	trains.teams.remove_at(1)
	trains.resolve(Content.library())
	assert_array(trains.problems).has_size(1)


func test_saving_a_vehicle_refreshes_the_units_built_from_it() -> void:
	Content.save_to = "user://test_unit_data"
	var tank := Content.fresh("vehicles", "m60a3") as VehicleData
	assert_int(Content.unit("us_m60a3_tank_plt_1983").strength).is_equal(16)
	tank.crew = 3
	Content.save("vehicles", tank)
	assert_int(Content.unit("us_m60a3_tank_plt_1983").strength).is_equal(12)
	Content.delete("vehicles", "m60a3")
	Content.save_to = ""
	Content.reload()


func test_camel_case_flags_are_read() -> void:
	var migrated := UnitData.migrator().migrate({"isEngineer": true, "isMedical": true})
	var unit := UnitData.from_dict(DictReader.new(migrated.data))
	assert_bool(unit.is_engineer).is_true()
	assert_bool(unit.is_medical).is_true()


func test_unknown_ammo_caps_are_dropped() -> void:
	var migrated := UnitData.migrator().migrate({"ammunition": {"ENGINEER_MUN": 5, "ATGM": 4}})
	var unit := UnitData.from_dict(DictReader.new(migrated.data))
	assert_dict(unit.stores).is_equal({Ammo.Type.ATGM: 4})


func test_defaults_match_the_old_template() -> void:
	var unit := UnitData.from_dict(DictReader.new({}))
	assert_float(unit.morale).is_equal(0.9)
	assert_array(unit.allowed_slots).is_equal(["INF"])
	assert_int(unit.size).is_equal(UnitData.Size.PLATOON)


func test_every_category_file_loads_and_round_trips() -> void:
	for file in _json_files("res://data/unit_categories"):
		var result := DataFile.read("res://data/unit_categories/" + file, UnitCategory.migrator())
		var cat := UnitCategory.from_dict(result.reader)
		assert_array(result.reader.issues).is_empty()
		assert_str(cat.id).is_equal(file.get_basename())
		assert_str(cat.title).is_not_empty()
		assert_dict(UnitCategory.from_dict(DictReader.new(cat.to_dict())).to_dict()).is_equal(
			cat.to_dict()
		)


func test_every_unit_names_a_known_category() -> void:
	for file in _json_files(UNITS_DIR):
		var unit := _load(file)
		var path := "res://data/unit_categories/%s.json" % unit.category_id
		assert_bool(FileAccess.file_exists(path)).override_failure_message(file).is_true()


func test_engineer_platoon_is_an_engineer() -> void:
	assert_bool(_load("us_acr_engr_plt_1983.json").is_engineer).is_true()


## Every weapon that fires ammunition has a stock of it (else it would never run out) and every
## stock has a weapon or a task using it.
func test_units_carry_ammunition_for_every_weapon() -> void:
	for file in _json_files(UNITS_DIR):
		var unit := _load(file)
		var fired: Array[Ammo.Type] = []
		for item in unit.equipment_in(EquipmentItem.Category.WEAPON):
			fired.append(item.ammo)
			(
				assert_int(unit.ammo_caps.get(item.ammo, 0))
				. override_failure_message(
					"%s: %s has no %s" % [file, item.name, Ammo.type_name(item.ammo)]
				)
				. is_greater(0)
			)
		for t: Ammo.Type in unit.ammo_caps:
			var used := t in fired or Ammo.is_engineer(t) or Ammo.is_indirect(t)
			(
				assert_bool(used)
				. override_failure_message(
					"%s carries %s nothing fires" % [file, Ammo.type_name(t)]
				)
				. is_true()
			)

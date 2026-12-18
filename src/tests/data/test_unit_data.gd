extends GdUnitTestSuite

const UNITS_DIR := "res://data/units"


func _load(file: String, dir := UNITS_DIR) -> UnitData:
	var result := DataFile.read("%s/%s" % [dir, file], UnitData.migrator())
	assert_str(result.error).is_empty()
	var unit := UnitData.from_dict(result.reader)
	assert_array(result.reader.issues).is_empty()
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
	var tank := _load("us_11acr_a_trp_2plt_tank_m60a3.json")
	assert_int(tank.kind).is_equal(UnitData.Kind.ARMOR)
	assert_int(tank.mobility).is_equal(Mobility.Profile.TRACKED)
	assert_str(tank.to_dict()["kind"]).is_equal("ARMOR")


func test_symbol_modifiers_round_trip_by_name() -> void:
	var tank := _load("us_11acr_a_trp_2plt_tank_m60a3.json")
	assert_int(tank.modifier_1).is_equal(UnitData.Modifier1.NONE)
	tank.modifier_1 = UnitData.Modifier1.HQ
	tank.modifier_2 = UnitData.Modifier2.AMPHIBIOUS
	var d := tank.to_dict()
	assert_str(d["modifier_2"]).is_equal("AMPHIBIOUS")
	var again := UnitData.from_dict(DictReader.new(d))
	assert_int(again.modifier_1).is_equal(UnitData.Modifier1.HQ)
	assert_int(again.modifier_2).is_equal(UnitData.Modifier2.AMPHIBIOUS)


func test_legacy_equipment_maps_count_and_ammo() -> void:
	var scout := _load("scout_plt_1a111_acr.json")
	var m2: Array = scout.equipment.filter(func(e: EquipmentItem) -> bool: return e.name == "M2HB")
	assert_int(m2.size()).is_equal(1)
	var item: EquipmentItem = m2[0]
	assert_int(item.category).is_equal(EquipmentItem.Category.WEAPON)
	assert_int(item.count).is_equal(6)
	assert_int(item.ammo).is_equal(Ammo.Type.HEAVY_WEAPONS)
	assert_int(scout.equipment_in(EquipmentItem.Category.RADIO).size()).is_equal(1)


func test_flat_equipment_keys_are_dropped_like_the_old_loader() -> void:
	var hw := _load("heavy_weapons_plt_1.json", "res://tests/data/legacy")
	assert_array(hw.equipment).is_empty()


func test_camel_case_flags_are_read() -> void:
	var migrated := UnitData.migrator().migrate({"isEngineer": true, "isMedical": true})
	var unit := UnitData.from_dict(DictReader.new(migrated.data))
	assert_bool(unit.is_engineer).is_true()
	assert_bool(unit.is_medical).is_true()


func test_unknown_ammo_caps_are_dropped() -> void:
	var migrated := UnitData.migrator().migrate({"ammunition": {"ENGINEER_MUN": 5, "ATGM": 4}})
	var unit := UnitData.from_dict(DictReader.new(migrated.data))
	assert_dict(unit.ammo_caps).is_equal({Ammo.Type.ATGM: 4})


func test_defaults_match_the_old_template() -> void:
	var unit := UnitData.from_dict(DictReader.new({}))
	assert_int(unit.strength).is_equal(36)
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
	assert_bool(_load("us_11acr_58engr_pl.json").is_engineer).is_true()


## Units written in the current format count real rounds: every weapon that fires ammunition has
## a stock of it (else it would never run out) and every stock has a weapon or a task using it.
func test_current_units_carry_ammunition_for_every_weapon() -> void:
	for file in _json_files(UNITS_DIR):
		var raw := JsonFile.read("%s/%s" % [UNITS_DIR, file])
		if not raw.data.has(SchemaMigrator.VERSION_KEY):
			continue  # an old file, revised unit by unit
		var unit := _load(file)
		var fired: Array[Ammo.Type] = []
		for item in unit.equipment_in(EquipmentItem.Category.WEAPON):
			if item.ammo != Ammo.Type.NONE:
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

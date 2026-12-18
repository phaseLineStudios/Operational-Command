extends GdUnitTestSuite
## Vehicle and weapon types: files load and round-trip, vehicles name weapons that exist, and
## the numbers behave (kinetic rounds weaken with range, armour by facing and kind).


func _json_files(dir: String) -> PackedStringArray:
	return Array(DirAccess.get_files_at(dir)).filter(
		func(f: String) -> bool: return f.ends_with(".json")
	)


func _round_trips(dir: String, build: Callable, migrator: SchemaMigrator) -> void:
	for file in _json_files(dir):
		var result := DataFile.read("%s/%s" % [dir, file], migrator)
		assert_str(result.error).is_empty()
		var r: Resource = build.call(result.reader)
		assert_array(result.reader.issues).override_failure_message(file).is_empty()
		assert_str(r.get("id")).is_equal(file.get_basename())
		var dict: Dictionary = r.call("to_dict")
		var again: Resource = build.call(DictReader.new(dict))
		assert_dict(again.call("to_dict")).is_equal(dict)


func test_every_library_file_loads_and_round_trips() -> void:
	_round_trips("res://data/weapons", WeaponData.from_dict, WeaponData.migrator())
	_round_trips("res://data/vehicles", VehicleData.from_dict, VehicleData.migrator())


func test_every_vehicle_names_weapons_that_exist() -> void:
	for v in Content.all_vehicles():
		for m in v.weapons:
			(
				assert_object(Content.weapon(m.weapon_id))
				. override_failure_message("%s: %s" % [v.id, m.weapon_id])
				. is_not_null()
			)


func test_kinetic_rounds_weaken_with_range_and_shaped_charges_do_not() -> void:
	var apds := WeaponData.new()
	apds.penetrator = WeaponData.Penetrator.KE
	apds.penetration_mm = 300.0
	apds.penetration_loss_per_km = 40.0
	assert_float(apds.penetration_at(1000.0)).is_equal(300.0)
	assert_float(apds.penetration_at(2000.0)).is_equal(260.0)
	assert_float(apds.penetration_at(500.0)).is_equal(320.0)
	var heat := WeaponData.new()
	heat.penetrator = WeaponData.Penetrator.HEAT
	heat.penetration_mm = 400.0
	heat.penetration_loss_per_km = 40.0  # ignored: a shaped charge does not slow down
	assert_float(heat.penetration_at(3000.0)).is_equal(400.0)


func test_an_unknown_ammunition_name_is_reported() -> void:
	var r := DictReader.new({"id": "typo", "ammo": "TANK_GUNS"})
	WeaponData.from_dict(r)
	assert_array(r.issues).is_not_empty()


func test_armour_by_facing_and_kind() -> void:
	var v := VehicleData.new()
	v.front_ke_mm = 250.0
	v.front_heat_mm = 300.0
	v.side_ke_mm = 70.0
	v.side_heat_mm = 80.0
	assert_float(v.armour_mm(true, WeaponData.Penetrator.KE)).is_equal(250.0)
	assert_float(v.armour_mm(true, WeaponData.Penetrator.HEAT)).is_equal(300.0)
	assert_float(v.armour_mm(false, WeaponData.Penetrator.KE)).is_equal(70.0)
	assert_float(v.armour_mm(false, WeaponData.Penetrator.HEAT)).is_equal(80.0)


func test_a_vehicle_with_weapons_round_trips() -> void:
	var v := VehicleData.new()
	v.id = "test_tank"
	v.weapons.append(WeaponMount.new("m68", 1, 63))
	v.night_sight = VehicleData.NightSight.THERMAL
	var again := VehicleData.from_dict(DictReader.new(v.to_dict()))
	assert_dict(again.to_dict()).is_equal(v.to_dict())
	assert_str(again.to_dict()["night_sight"]).is_equal("THERMAL")

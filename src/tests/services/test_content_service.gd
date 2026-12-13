extends GdUnitTestSuite

var _content: ContentService


func before_test() -> void:
	_content = auto_free(ContentService.new())


func test_loads_typed_content_by_id() -> void:
	assert_str(_content.unit("infantry_plt_1").id).is_equal("infantry_plt_1")
	assert_str(_content.terrain("fulda_gap").id).is_not_empty()
	assert_str(_content.unit_category("us_army").title).is_equal("U.S. Army")


func test_same_instance_is_cached() -> void:
	assert_object(_content.scenario("us_crested_cap")).is_same(_content.scenario("us_crested_cap"))
	var before := _content.scenario("us_crested_cap")
	_content.reload()
	assert_object(_content.scenario("us_crested_cap")).is_not_same(before)


func test_unknown_id_gives_null() -> void:
	assert_object(_content.unit("no_such_unit")).is_null()
	assert_array(_content.units(["infantry_plt_1", "no_such_unit"])).has_size(1)


func test_campaigns_and_their_scenarios_are_ordered() -> void:
	var orders := _content.all_campaigns().map(func(c: CampaignData) -> int: return c.order)
	var sorted := orders.duplicate()
	sorted.sort()
	assert_array(orders).is_equal(sorted)
	var nato := _content.campaign("nato_1985_west_ger")
	var ids := _content.campaign_scenarios(nato).map(func(s: ScenarioData) -> String: return s.id)
	assert_array(ids).is_equal(["us_crested_cap", "Rhine_Bridge", "wg_border_probe"])


func test_lists_every_file_of_a_kind() -> void:
	assert_int(_content.all_units().size()).is_equal(_count("res://data/units", "json"))
	assert_int(_content.all_scenarios().size()).is_equal(_count("res://data/scenarios", "json"))
	assert_int(_content.all_terrains().size()).is_equal(_count("res://data/terrains", "json"))
	assert_int(_content.all_brushes().size()).is_equal(_count(_content.brush_dir, "tres"))


func test_configs_are_available() -> void:
	assert_bool(_content.ammo_damage().effect(Ammo.Type.HEAVY_WEAPONS).anti_vehicle).is_true()
	assert_float(_content.ammo_damage().effect(Ammo.Type.TANK_GUN).vehicle_damage).is_equal(16.0)
	assert_float(_content.ammo_damage().effect(Ammo.Type.NONE).damage).is_equal(0.0)
	assert_float(_content.terrain_effects().min_accuracy).is_equal(0.1)


func _count(dir: String, extension: String) -> int:
	return (
		Array(DirAccess.get_files_at(dir))
		. filter(func(f: String) -> bool: return f.get_extension() == extension)
		. size()
	)

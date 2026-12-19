extends GdUnitTestSuite

const LEGACY := {
	"save_id": "save_1",
	"save_name": "Save 1",
	"campaign_id": "nato_1985_west_ger",
	"created_timestamp": 1700000000.0,
	"last_played_timestamp": 1700000100.0,
	"completed_missions": ["us_crested_cap"],
	"current_mission": "Rhine_Bridge",
	"furthest_mission": "us_crested_cap",
	"total_playtime_seconds": 321.5,
	"unit_states":
	{
		"infantry_plt_1":
		{
			"state_strength": 30.0,
			"state_injured": 4.0,
			"state_equipment": 0.8,
			"cohesion": 0.9,
			"state_ammunition": {"SMALL_ARMS": 120.0, "small_arms": 30},
			"experience": 25.0,
		}
	},
	"mission_start_states":
	{"us_crested_cap": {"infantry_plt_1": {"state_strength": 36.0, "experience": 0.0}}},
}


func _migrated() -> CampaignSave:
	var result := CampaignSave.migrator().migrate(LEGACY)
	assert_bool(result.ok).is_true()
	var reader := DictReader.new(result.data)
	var save := CampaignSave.from_dict(reader)
	assert_array(reader.issues).is_empty()
	return save


func test_legacy_save_migrates() -> void:
	var save := _migrated()
	assert_int(save.created_timestamp).is_equal(1700000000)
	assert_bool(save.is_mission_completed("us_crested_cap")).is_true()
	var state := save.unit_state("infantry_plt_1")
	assert_float(state.strength).is_equal(30.0)
	assert_array(state.vehicles).is_empty()  # the old equipment bar has no vehicles to map to
	assert_dict(state.ammo).is_equal({Ammo.Type.SMALL_ARMS: 120})
	assert_float(state.experience).is_equal(25.0)
	var start: UnitState = save.mission_start_states["us_crested_cap"]["infantry_plt_1"]
	assert_float(start.strength).is_equal(36.0)


func test_save_round_trips() -> void:
	var save := _migrated()
	var again := CampaignSave.from_dict(DictReader.new(save.to_dict()))
	assert_dict(again.to_dict()).is_equal(save.to_dict())


func test_fresh_state_comes_from_template() -> void:
	var template := UnitData.new()
	template.strength = 12
	template.ammo_caps = {Ammo.Type.ATGM: 4}
	var state := UnitState.fresh(template)
	assert_float(state.strength).is_equal(12.0)
	assert_dict(state.ammo).is_equal({Ammo.Type.ATGM: 4})
	state.ammo[Ammo.Type.ATGM] = 0
	assert_int(template.ammo_caps[Ammo.Type.ATGM]).is_equal(4)

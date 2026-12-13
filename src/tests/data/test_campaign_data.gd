extends GdUnitTestSuite

const DIR := "res://data/campaigns"


func test_every_campaign_file_loads_and_round_trips() -> void:
	var files := Array(DirAccess.get_files_at(DIR)).filter(
		func(f: String) -> bool: return f.ends_with(".json")
	)
	assert_int(files.size()).is_greater(0)
	for file: String in files:
		var result := DataFile.read("%s/%s" % [DIR, file], CampaignData.migrator())
		var campaign := CampaignData.from_dict(result.reader)
		assert_array(result.reader.issues).is_empty()
		assert_str(campaign.id).is_equal(file.get_basename())
		assert_array(campaign.scenario_ids).is_not_empty()
		var again := CampaignData.from_dict(DictReader.new(campaign.to_dict()))
		assert_dict(again.to_dict()).is_equal(campaign.to_dict())


func test_scenarios_key_is_renamed() -> void:
	var result := DataFile.read(DIR + "/nato_1985_west_ger.json", CampaignData.migrator())
	var campaign := CampaignData.from_dict(result.reader)
	assert_array(campaign.scenario_ids).is_equal(
		["us_crested_cap", "Rhine_Bridge", "us_border_probe"]
	)
	assert_int(campaign.order).is_equal(0)


func test_written_file_reads_back_at_current_version() -> void:
	var campaign := CampaignData.new()
	campaign.id = "test"
	campaign.scenario_ids = ["a", "b"]
	var path := "user://test_campaign.json"
	assert_int(DataFile.write(path, CampaignData.migrator(), campaign.to_dict())).is_equal(OK)
	var raw := JsonFile.read(path)
	var version: int = raw.data["schema_version"]
	assert_int(version).is_equal(1)
	var back := CampaignData.from_dict(DataFile.read(path, CampaignData.migrator()).reader)
	assert_array(back.scenario_ids).is_equal(["a", "b"])
	DirAccess.remove_absolute(path)

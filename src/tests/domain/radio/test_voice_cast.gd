extends GdUnitTestSuite
## Every unit and station gets a voice of its own until they run out; HQ keeps its voice.


func _units(n: int) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for i in n:
		var u := SimUnit.new()
		u.id = "u%d" % i
		out.append(u)
	return out


func test_units_and_stations_get_voices_no_one_else_has() -> void:
	var units := _units(3)
	units[2].voice = "a"
	var cast := VoiceCast.new(units, [RadioVoices.HQ, "a", "b", "c", "d"])
	assert_str(cast.voice_for(units[0])).is_equal("b")
	assert_str(cast.voice_for(units[1])).is_equal("c")
	assert_str(cast.voice_for(units[2])).is_equal("a")
	assert_str(cast.voice_for(null, "RANGE CONTROL")).is_equal("d")
	assert_str(cast.voice_for(null, "RANGE CONTROL")).is_equal("d")
	assert_str(cast.voice_for(null)).is_equal(RadioVoices.HQ)


func test_voices_are_used_again_once_all_are_taken() -> void:
	var units := _units(5)
	var cast := VoiceCast.new(units, [RadioVoices.HQ, "a", "b"])
	var got: Array[String] = []
	for u in units:
		got.append(cast.voice_for(u))
	assert_array(got).contains_exactly(["a", "b", "a", "b", "a"])


func test_a_mission_sounds_the_same_each_time() -> void:
	var first := VoiceCast.new(_units(4))
	var again := VoiceCast.new(_units(4))
	for u in _units(4):
		assert_str(again.voice_for(u)).is_equal(first.voice_for(u))

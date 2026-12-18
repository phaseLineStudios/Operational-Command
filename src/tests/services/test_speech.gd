extends GdUnitTestSuite
## Speech wrappers: transcript assembly, vocabulary check, and staying quiet when not set up.


func test_transcript_grows_revises_and_commits() -> void:
	var t := SpeechTranscript.new()
	t.update_partial("alpha")
	t.update_partial("alpha move")
	assert_str(t.text()).is_equal("alpha move")
	t.update_partial("alpha moves")  # revised guess replaces the segment
	assert_str(t.text()).is_equal("alpha moves")
	t.commit("alpha move north")
	t.update_partial("five hundred")
	assert_str(t.text()).is_equal("alpha move north five hundred")
	t.reset()
	assert_str(t.text()).is_empty()


func test_result_text_reads_json_or_plain() -> void:
	assert_str(SpeechTranscript.result_text('{"text": " alpha hold "}')).is_equal("alpha hold")
	assert_str(SpeechTranscript.result_text('{"partial": "alpha"}')).is_equal("alpha")
	assert_str(SpeechTranscript.result_text("bravo")).is_equal("bravo")


func test_vocabulary_check_finds_unknown_words() -> void:
	var missing := SpeechVocabulary.missing(PackedStringArray(["alpha", "xray", "[unk]"]))
	assert_array(Array(missing)).contains_exactly(["xray"])


func test_services_do_nothing_until_set_up() -> void:
	var tts: TextToSpeechService = auto_free(TextToSpeechService.new())
	assert_bool(tts.say("ALPHA, moving out.")).is_false()
	assert_bool(tts.is_speaking()).is_false()
	var stt: SpeechToTextService = auto_free(SpeechToTextService.new())
	var errors: Array[String] = []
	stt.error.connect(func(m: String) -> void: errors.append(m))
	stt.start()
	assert_bool(stt.is_listening()).is_false()
	assert_array(errors).has_size(1)


func test_the_recogniser_gets_both_channels_at_its_own_rate() -> void:
	var one_side := PackedVector2Array()
	for i in 480:
		one_side.append(Vector2(0.0, 0.5))  # a microphone that records on the right only
	var out := SpeechToTextService.for_recogniser(one_side, 48000.0)
	assert_int(out.size()).is_equal(441)
	assert_float(out[100].x).is_equal_approx(0.25, 0.0001)
	assert_int(SpeechToTextService.for_recogniser(one_side, 44100.0).size()).is_equal(480)


func test_the_microphone_keeps_running_while_the_game_is_paused() -> void:
	get_tree().paused = true
	assert_bool(SpeechToText.can_process()).is_true()
	get_tree().paused = false


func test_every_voice_has_a_model_speaking_at_one_rate() -> void:
	var ids := RadioVoices.ids()
	assert_int(ids.size()).is_greater(30)
	assert_bool(RadioVoices.HQ in ids).is_true()
	for v in RadioVoices.all():
		var model := "res://third_party/piper/voices/" + str(v["model"])
		assert_bool(FileAccess.file_exists(model)).override_failure_message(model).is_true()
		var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(model + ".json"))
		var audio: Dictionary = config["audio"]
		var rate: int = audio["sample_rate"]
		var speakers: int = config.get("num_speakers", 1)
		var speaker: int = v.get("speaker", 0)
		assert_int(rate).is_equal(22050)
		assert_int(speaker).is_less(speakers)
		assert_int(ids.count(v["id"])).is_equal(1)

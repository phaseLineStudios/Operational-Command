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


func test_the_recogniser_measures_queues_and_finishes_on_its_thread() -> void:
	if not ClassDB.class_exists("Vosk"):
		return  # no extension on this platform (CI)
	var vosk: Node = ClassDB.instantiate("Vosk")
	var model := ProjectSettings.globalize_path(SpeechToTextService.MODEL_PATH)
	vosk.call("init_wordlist", model, '["alpha", "[unk]"]', 48000.0)
	vosk.call("start")
	var one_side := PackedVector2Array()
	one_side.resize(4800)
	one_side.fill(Vector2(0.0, 0.5))  # a microphone that records on the right only
	var level: float = vosk.call("push", one_side, 0.0)
	assert_float(level).is_equal_approx(0.5, 0.0001)
	for i in 20:
		vosk.call("push", PackedVector2Array(), 0.0)
		vosk.call("push", one_side, 0.9)  # under the gate: silence
	vosk.call("finish")
	vosk.call("wait")
	assert_bool(vosk.call("is_finished")).is_true()
	var pieces: PackedStringArray = vosk.call("take_results")
	assert_int(pieces.size()).is_equal(1)  # the final piece; nothing was said
	assert_str(SpeechTranscript.result_text(pieces[0])).is_empty()
	# Sound of a transmission never reaches the next one.
	for i in 10:
		vosk.call("push", one_side, 0.0)
	vosk.call("start")
	assert_bool(vosk.call("is_finished")).is_false()
	vosk.call("finish")
	vosk.call("wait")
	assert_int((vosk.call("take_results") as PackedStringArray).size()).is_equal(1)
	vosk.free()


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


func test_voices_read_grids_digit_by_digit_and_lima_whole() -> void:
	var f := TextToSpeechService.spoken_form
	assert_str(f.call("Move to grid 652 819.")).is_equal(
		"Move to grid six five two, eight one nine."
	)
	assert_str(f.call("Grid 0346, over")).is_equal("Grid zero three four six, over")
	assert_str(f.call("Sabre 6, ALPHA, Lima Charlie, over.")).is_equal(
		"Sabre 6, ALPHA, Leemah Charlie, over."
	)
	assert_str(f.call("300 metres, grid 1 at 2 grid")).is_equal("300 metres, grid one at 2 grid")
	assert_str(f.call("Limabean, gridiron 12")).is_equal("Limabean, gridiron 12")

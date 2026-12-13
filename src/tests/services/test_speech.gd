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

extends GdUnitTestSuite
## The scripting docs: docs/scripting.md is current, and everything scripts can use is
## documented. Run with WRITE_SCRIPT_DOCS=1 to rewrite the file.

const FILE := "res://../docs/scripting.md"


func test_docs_file_is_current() -> void:
	var want := ScriptReference.markdown()
	var path := ProjectSettings.globalize_path(FILE)
	if OS.get_environment("WRITE_SCRIPT_DOCS") == "1":
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(want)
		f.close()
	var have := FileAccess.get_file_as_string(path)
	(
		assert_str(have)
		. override_failure_message(
			"docs/scripting.md is out of date: run this test with WRITE_SCRIPT_DOCS=1"
		)
		. is_equal(want)
	)


func test_every_function_type_and_event_is_documented_in_a_section() -> void:
	var host := MissionHost.new()
	for name: String in host.docs:
		var d := host.docs[name]
		assert_str(d.help).override_failure_message(name).is_not_empty()
		assert_bool(d.group in ScriptReference.GROUPS).override_failure_message(name).is_true()
	for type: String in host.types:
		assert_bool(type in ScriptReference.TYPES).override_failure_message(type).is_true()
	for name: String in host.events:
		var group := host.events[name].group
		assert_bool(group in ScriptReference.EVENT_GROUPS).override_failure_message(name).is_true()


func test_every_documented_example_compiles() -> void:
	var host := MissionHost.new()
	var scenario := ScenarioData.new()
	scenario.briefing = Briefing.new()
	for id: String in ["bridge"]:
		var o := Objective.new()
		o.id = id
		scenario.briefing.objectives.append(o)
	var t := ScenarioTrigger.new()
	t.id = "ambush"
	scenario.triggers.append(t)
	host = MissionHost.new(scenario)
	for name: String in host.docs:
		var example := host.docs[name].example
		if example == "":
			continue
		var code := ScriptCompiler.compile(example.replace("{ ... }", "{ }"), host)
		assert_array(Array(code.problems)).override_failure_message(example).is_empty()


func test_the_help_search_keeps_matching_lines_under_their_headings() -> void:
	var text := "# Reference\n## Units\n- `unit(x)`: a unit\n- `units()`: all\n## Radio\n- `radio(t)`"
	assert_str(ScriptHelp.filter(text, "radio")).is_equal("# Reference\n## Radio\n- `radio(t)`")
	assert_str(ScriptHelp.filter(text, "zzz")).contains("Nothing matches")
	assert_str(MarkdownText.to_bbcode("## Hi `a[0]`")).contains("a[lb]0]")
	assert_str(MarkdownText.to_bbcode("- one\n  two *x*\n\nthree")).is_equal(
		"• one two [i]x[/i]\n\nthree"
	)

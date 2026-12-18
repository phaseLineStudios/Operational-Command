extends GdUnitTestSuite
## The scripting help: every function, method, object and event has a page, links lead
## somewhere, every example compiles, and docs/scripting/ matches the pages. Run with
## WRITE_SCRIPT_DOCS=1 to rewrite docs/scripting/.

const DOCS := "res://../docs/scripting"

var _host: MissionHost


func before() -> void:
	var scenario := ScenarioData.new()
	scenario.briefing = Briefing.new()
	for id: String in ["bridge", "hold_town", "protect_convoy"]:
		var o := Objective.new()
		o.id = id
		scenario.briefing.objectives.append(o)
	for id: String in ["town", "ambush", "bridge_area"]:
		var t := ScenarioTrigger.new()
		t.id = id
		scenario.triggers.append(t)
	_host = MissionHost.new(scenario)


func test_everything_has_a_page_and_every_link_leads_to_one() -> void:
	var pages := ScriptPages.new(_host)
	assert_array(Array(pages.problems)).is_empty()
	assert_object(pages.find(ScriptPages.START)).is_not_null()
	assert_array(pages.in_section("lessons")).is_not_empty()
	assert_array(pages.in_section("recipes")).is_not_empty()


func test_every_function_and_event_group_is_in_the_sidebar() -> void:
	for p: ScriptPages.Page in ScriptPages.new(_host).pages.values():
		var groups := ScriptPages.GROUPS if p.folder == "functions" else ScriptPages.EVENT_GROUPS
		if p.folder in ["functions", "events"]:
			assert_bool(p.group in groups).override_failure_message(p.group).is_true()


func test_every_api_page_has_an_example() -> void:
	for p: ScriptPages.Page in ScriptPages.new(_host).pages.values():
		if p.folder in ["functions", "methods", "events"]:
			var examples := MarkdownText.code_blocks(p.text).filter(
				func(b: Array) -> bool: return b[0] == ""
			)
			assert_array(examples).override_failure_message("%s has no example" % p.name)
			assert_array(examples).is_not_empty()


## A block compiles on its own as a mission script, or as a trigger box after one of the
## page's earlier blocks (a mission script it builds on).
func test_every_example_compiles() -> void:
	for p: ScriptPages.Page in ScriptPages.new(_host).pages.values():
		var earlier: Array[ScriptCode] = []
		for block: Array in MarkdownText.code_blocks(p.text):
			if block[0] != "":
				continue
			var source: String = block[1]
			var alone := ScriptCompiler.compile(source, _host, null, true)
			var ok := alone.problems.is_empty()
			for library in earlier:
				ok = ok or ScriptCompiler.compile(source, _host, library).problems.is_empty()
			if not ok:
				fail("%s: example does not compile: %s\n%s" % [p.name, alone.problems, source])
			if alone.problems.is_empty():
				earlier.append(alone)


func test_docs_folder_is_current() -> void:
	var want := ScriptPages.new(_host).export_files()
	var dir := ProjectSettings.globalize_path(DOCS)
	if OS.get_environment("WRITE_SCRIPT_DOCS") == "1":
		_clear(dir)
		for path: String in want:
			DirAccess.make_dir_recursive_absolute(dir.path_join(path).get_base_dir())
			var f := FileAccess.open(dir.path_join(path), FileAccess.WRITE)
			f.store_string(want[path])
			f.close()
	var stale := "docs/scripting is out of date: run this test with WRITE_SCRIPT_DOCS=1"
	for path: String in want:
		var have := FileAccess.get_file_as_string(dir.path_join(path))
		assert_str(have).override_failure_message("%s (%s)" % [stale, path]).is_equal(want[path])
	assert_int(_count(dir)).override_failure_message(stale).is_equal(want.size())


func test_search_finds_pages_by_title_first() -> void:
	var pages := ScriptPages.new(_host)
	var found := pages.search("sleep")
	assert_str(found[0].name).is_equal("sleep")
	assert_array(pages.search("zzzzqq")).is_empty()
	assert_str(pages.find_word("say").name).is_equal("Unit.say")


func test_markdown_links_tables_and_code() -> void:
	var titles := func(name: String) -> String: return "unit()" if name == "unit" else ""
	var md := "See [[unit]] or [[unit|this]].\n\n| A | B |\n|---|---|\n| `a \\|\\| b` | 2 * 3 |"
	var bb := MarkdownText.to_bbcode(md, titles)
	assert_str(bb).contains("[url=page:unit]").contains("unit()").contains("this[/color][/url]")
	assert_str(bb).contains("[table=2]").contains("a ||").contains("2 * 3")
	var code := MarkdownText.to_bbcode("```\nlet a = [1] // note\n```")
	assert_str(code).contains("[url=copy:0]").contains("[lb]1]").contains("// note")
	assert_str(MarkdownText.to_bbcode("```wrong\nx\n```")).not_contains("copy:")
	assert_str(MarkdownText.to_bbcode("- one\n  two *x*")).contains("one two [i]x[/i]")


func test_the_help_opens_on_a_page_and_follows_links() -> void:
	var holder: Control = auto_free(Control.new())
	add_child(holder)
	var help := ScriptHelp.open(holder, _host, "sleep")
	assert_str(help.current()).is_equal("sleep")
	help.show_page("setTimer")
	help.call("_go", -1)
	assert_str(help.current()).is_equal("sleep")
	help.search.text = "timer"
	help.search.text_changed.emit("timer")
	assert_int(help.tree.get_root().get_child(0).get_child_count()).is_greater(1)
	help.window().queue_free()


static func _clear(dir: String) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_clear(dir.path_join(sub))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))


static func _count(dir: String) -> int:
	var n := DirAccess.get_files_at(dir).size()
	for sub in DirAccess.get_directories_at(dir):
		n += _count(dir.path_join(sub))
	return n

extends GdUnitTestSuite
## The trigger script language: parsing, load-time checks and running.


class Api:
	extends RefCounted
	var notes: Array = []

	func note(v: Variant) -> void:
		notes.append(v)

	func twice(v: int) -> int:
		return v * 2


var api := Api.new()


func _run(src: String, context := {}) -> Array:
	var p := ScriptProgram.new(src, PackedStringArray(["note", "twice"]), context.keys())
	assert_array(Array(p.problems)).is_empty()
	ScriptRun.new(p, "test", context).resume(api)
	return api.notes


func before_test() -> void:
	api.notes.clear()


func test_statements_locals_and_branches() -> void:
	var src := """
# set up
var a = twice(2); var b := a + 1
var c: int = 10
if a > 10:
	note("big")
elif b == 5:
	note("five")
	if c == 10:
		note("nested")
else:
	note("small")
a = a + c
note(a)
"""
	assert_array(_run(src)).is_equal(["five", "nested", 14])


func test_statements_run_over_lines_and_strings_keep_separators() -> void:
	var src := """note("a; b # not a comment")
note(twice(
	3
) +
	1)
var s = "x".to_upper(); note(s)"""
	assert_array(_run(src)).is_equal(["a; b # not a comment", 7, "X"])


func test_context_names_are_read_and_locals_win() -> void:
	assert_array(_run("note(count)\nvar count = 2\nnote(count)", {"count": 5})).is_equal([5, 2])


func test_problems_are_found_at_load_with_their_line() -> void:
	var src := 'note(1)\nnote(nope)\nexplode(2)\nnote("ok").bogus()\nelse:\nx = 3\nnote((1)'
	var p := ScriptProgram.new(src, PackedStringArray(["note"]), PackedStringArray())
	assert_array(Array(p.problems)).has_size(5)
	assert_str(p.problems[0]).contains("line 2").contains("nope")
	assert_str(p.problems[1]).contains("line 3").contains("explode")
	assert_str(p.problems[2]).contains("line 5").contains("else")
	assert_str(p.problems[3]).contains("line 6").contains("'x'")
	assert_str(p.problems[4]).contains("line 7")


func test_api_internals_cannot_be_called() -> void:
	for src: String in ["get_script()", "set('notes', [])", "_private()", "notes"]:
		var p := ScriptProgram.new(src, PackedStringArray(["note"]), PackedStringArray())
		assert_array(Array(p.problems)).override_failure_message(src).has_size(1)


func test_conditions_need_every_line_truthy() -> void:
	var names := PackedStringArray(["n"])
	var p := ScriptProgram.new("n > 1\nn < 5", PackedStringArray(), names)
	assert_bool(ScriptRun.check(p, api, {"n": 3})).is_true()
	assert_bool(ScriptRun.check(p, api, {"n": 7})).is_false()
	var empty := ScriptProgram.new("", PackedStringArray(), names)
	assert_bool(ScriptRun.check(empty, api, {})).is_true()
	var failing := ScriptProgram.new("n.missing_method()", PackedStringArray(), names)
	assert_bool(ScriptRun.check(failing, api, {"n": 1})).is_false()

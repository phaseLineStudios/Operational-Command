extends GdUnitTestSuite
## The scripting language on its own: syntax, values, control flow, functions, waits and the
## problems the compiler and a run report.


## A host with a wait and an event, as a mission's would offer.
class TestHost:
	extends ScriptHost
	var said: Array = []

	func _init() -> void:
		super()
		add(ScriptDoc.new("sleep", "seconds", "Wait."))
		add(ScriptDoc.new("say", "value", "Remember a value."))
		events["onThing"] = ScriptDoc.new("onThing", "what", "A thing happened.")

	func call_function(run: ScriptRun, name: String, args: Array) -> Variant:
		match name:
			"sleep":
				run.wait = ScriptRun.Wait.MISSION_TIME
				return null
			"say":
				said.append(args[0])
				return null
		return super.call_function(run, name, args)


var _host: TestHost


func before_test() -> void:
	_host = TestHost.new()


# The value [param source]'s top level returns.
func _eval(source: String) -> Variant:
	var code := ScriptCompiler.compile(source, _host)
	assert_array(Array(code.problems)).override_failure_message(str(code.problems)).is_empty()
	var run := ScriptRun.evaluate(code, _host, "test", {})
	assert_str(run.error).is_empty()
	return run.result


func _problems(source: String, library: ScriptCode = null, is_library := false) -> String:
	return "\n".join(ScriptCompiler.compile(source, _host, library, is_library).problems)


func test_arithmetic_and_text_follow_javascript() -> void:
	assert_that(_eval("return 1 + 2 * 3")).is_equal(7)
	assert_that(_eval("return 7 / 2")).is_equal(3.5)
	assert_that(_eval("return 10 / 2")).is_equal(5)
	assert_that(_eval("return 2 ** 3 ** 2")).is_equal(512.0)
	assert_that(_eval("return 7 % 3")).is_equal(1)
	assert_that(_eval('return "a" + 1 + 2')).is_equal("a12")
	assert_that(_eval('return "n=" + 2.0')).is_equal("n=2")
	assert_that(_eval('return 1 == 1.0 && 1 === 1 && "1" != 1')).is_equal(true)
	assert_that(_eval('return !0 && !null && !"" && ![] == false')).is_equal(true)
	assert_that(_eval('return 3 > 2 ? "yes" : "no"')).is_equal("yes")


func test_variables_and_blocks() -> void:
	var src := """
	let x = 1
	x += 4; x *= 2
	x++
	let y = x--
	{ let x = 100 }   // a block's own x
	return [x, y]
	"""
	assert_that(_eval(src)).is_equal([10, 11])


func test_if_else_and_loops() -> void:
	var src := """
	let out = []
	for (let i = 0; i < 6; i++) {
		if (i == 1) { continue }
		else if (i == 4) { break }
		else out.push(i)
	}
	let n = 0
	while (n < 3) n++
	for (let word of ["a", "b"]) out.push(word)
	for (let key in {k: 1, j: 2}) out.push(key)
	return [out, n]
	"""
	assert_that(_eval(src)).is_equal([[0, 2, 3, "a", "b", "k", "j"], 3])


func test_functions_defaults_and_recursion() -> void:
	var src := """
	return fact(5) + greet().length + greet("Bo").length
	function fact(n) { if (n <= 1) { return 1 } return n * fact(n - 1) }
	function greet(name = "world") { return "hello " + name }
	"""
	assert_that(_eval(src)).is_equal(120 + 11 + 8)


func test_lists_objects_and_text() -> void:
	var src := """
	let score = {kills: 1, "lost tanks": 0}
	score.kills += 2
	score["lost tanks"]++
	let names = ["ALPHA", "BRAVO"]
	names.push("CHARLIE")
	names[0] = "alpha"
	return [score.kills, score["lost tanks"], names.length, names.join("-"),
		names.includes("BRAVO"), "BRAVO".toLowerCase(), Object.keys(score),
		"kills" in score, score.missing, Math.max(3, 9, 4), pos(3, 4).distanceTo(pos(0, 0))]
	"""
	assert_that(_eval(src)).is_equal(
		[
			3,
			1,
			3,
			"alpha-BRAVO-CHARLIE",
			true,
			"bravo",
			["kills", "lost tanks"],
			true,
			null,
			9.0,
			5.0
		]
	)


func test_a_sleep_pauses_inside_loops_and_functions() -> void:
	var code := ScriptCompiler.compile(
		"for (let i = 0; i < 3; i++) { step(i) }\nfunction step(i) { say(i); sleep(5) }", _host
	)
	var run := ScriptRun.new(code, _host, "test", {})
	run.resume()
	assert_array(_host.said).is_equal([0])
	assert_int(run.wait).is_equal(ScriptRun.Wait.MISSION_TIME)
	run.resume()
	run.resume()
	assert_array(_host.said).is_equal([0, 1, 2])
	run.resume()
	assert_bool(run.is_done()).is_true()


func test_the_mission_script_shares_globals_and_functions() -> void:
	var lib := ScriptCompiler.compile(
		"let kills = 0\nfunction addKill() { kills++ }", _host, null, true
	)
	var globals := {}
	ScriptRun.evaluate(lib, _host, "mission", globals)
	var trigger := ScriptCompiler.compile("addKill(); addKill(); return kills", _host, lib)
	assert_array(Array(trigger.problems)).is_empty()
	assert_that(ScriptRun.evaluate(trigger, _host, "trigger", globals).result).is_equal(2)
	assert_that(globals["kills"]).is_equal(2)


func test_mistakes_are_found_before_running() -> void:
	assert_str(_problems("let x = \n")).contains("line 2: expected a value")
	assert_str(_problems("if (x) { }")).contains("unknown name 'x'")
	assert_str(_problems("nope()")).contains("unknown function 'nope'")
	assert_str(_problems("sleep()")).contains("sleep takes 1 argument(s), not 0")
	assert_str(_problems("break")).contains("break outside a loop")
	assert_str(_problems("const a = 1; a = 2")).contains("'a' is a const")
	var lib := ScriptCompiler.compile("const LIMIT = 1\nlet n = 0", _host, null, true)
	assert_str(_problems("LIMIT = 2", lib)).contains("'LIMIT' is a const")
	assert_str(_problems("n = 2", lib)).is_empty()
	assert_str(_problems("const L = 1\nfunction f() { L++ }", null, true)).contains("is a const")
	assert_str(_problems('let s = "open')).contains("text not closed")
	assert_str(_problems("{ say(1)")).contains("{ not closed")
	assert_str(_problems("function onThin(w) {}", null, true)).contains("no event 'onThin'")
	assert_str(_problems("function onThing(w) {}", null, true)).is_empty()
	assert_str(_problems("let x = sleep")).contains("sleep is a function")


func test_mistakes_while_running_stop_the_run_with_their_line() -> void:
	for case: Array in [
		["let a = 1\nlet b = a / 0", "line 2: division by zero"],
		["let u = null\nreturn u.strength", "line 2: cannot read .strength of null"],
		["while (true) {}", "endless loop"],
		["function f() { return f() }\nf()", "calls itself"],
		['return "a" < 1', "cannot compare"],
	]:
		var source: String = case[0]
		var expected: String = case[1]
		var run := ScriptRun.evaluate(ScriptCompiler.compile(source, _host), _host, "test", {})
		assert_str(run.error).contains(expected)
		assert_bool(run.is_done()).is_true()


func test_a_condition_cannot_wait() -> void:
	var run := ScriptRun.evaluate(ScriptCompiler.compile("sleep(1)", _host), _host, "c", {})
	assert_str(run.error).contains("cannot wait")

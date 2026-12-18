class_name ScriptReference
extends RefCounted
## The scripting documentation: a guide to the language ([constant GUIDE], Markdown) and the
## reference of every function, value, object type and event, made from the docs the code
## registers in [MissionHost]. The editor's help dialog shows both; docs/scripting.md is
## [method markdown] (a test keeps it current).

## Order of the function groups in the reference.
const GROUPS: Array[String] = [
	"Language",
	"Mission",
	"Units",
	"Radio and dialogs",
	"Player actions",
	"Commanders",
	"Waits and timers",
]
## Order of the object types in the reference.
const TYPES: Array[String] = [
	"Unit", "Objective", "Trigger", "Position", "List", "Text", "Math", "Object"
]
## Order of the event groups.
const EVENT_GROUPS: Array[String] = ["Mission flow", "Units", "Supplies and fire", "Player actions"]

const GUIDE := """# Scenario scripting

Scenarios are brought to life with small scripts. The language looks like JavaScript: blocks
in `{ }`, `let` for variables, `function` for functions, `&&` / `||` / `!` for and / or /
not. Semicolons are optional.

## Where scripts go

- **Mission script** (Attributes > Mission Script): code every trigger shares. Its top level
  runs once when the mission loads. Variables declared there with `let` are *globals*: every
  trigger can read and change them. Functions written there can be called from any trigger.
  Functions named after an event (see Events) run each time that event happens.
- **Trigger boxes**, three per trigger:
  - *Condition* is checked again and again while the mission runs. It must `return true` for
    the trigger to activate (an empty condition counts as true). It cannot wait.
  - *On activate* runs when the trigger activates, *on deactivate* when its condition stops
    holding. Inside these boxes `thisTrigger` is the trigger itself.

## Values

```
let count = 3              // numbers
let name = "ALPHA"         // text, in "double" or 'single' quotes
let ready = true           // true / false
let nobody = null          // nothing
let names = ["ALPHA", "BRAVO"]       // a list
let score = {kills: 0, lost: 0}     // an object
const LIMIT = 10           // a const cannot change
```

- `+` adds numbers and joins text: `"Platoon " + 2` is `"Platoon 2"`.
- `/` divides exactly (`7 / 2` is `3.5`), `%` is the remainder, `**` the power.
- `==` and `===` both test equality strictly (`"1" == 1` is false); `!=` / `!==` the opposite.
- `x += 2`, `x -= 1`, `x *= 3`, `x++`, `x--` change a variable.
- `cond ? a : b` picks a when cond holds, b when not.
- False are `false`, `0`, `""` and `null`; everything else is true.

Lists and objects:

```
names.push("CHARLIE")      // add at the end
names.length               // how many
names[0]                   // the first item
score.kills += 1           // fields with a dot ...
score["lost"]              // ... or in brackets
"kills" in score           // true if the object has that key
Object.keys(score)         // ["kills", "lost"]
```

## Decisions and loops

```
if (unit("ALPHA").strength < 10) {
    radio("Alpha is badly hurt.")
} else if (time() > 600) {
    radio("Ten minutes in.")
} else {
    print("all quiet")
}

for (let i = 0; i < 3; i++) { ... }               // counting
for (let u of units("enemy")) { ... }             // every item of a list
for (let key in score) { ... }                    // every key of an object
while (thisTrigger.countInside("enemy") > 0) { sleep(10) }
```

`break` leaves a loop, `continue` goes on with its next round. A loop that runs a very long
time without a wait is stopped with an error: put a `sleep(...)` in loops that wait for
something.

## Functions

```
function report(callsign, what = "status") {
    let u = unit(callsign)
    if (u == null) { return false }
    u.say(what + ": " + u.strength + " left")
    return true
}
report("ALPHA")
```

Parameters with `= value` may be left out. Functions go at the top level of a script; the
mission script's functions can be called from every trigger.

## Game objects

Functions such as `unit("ALPHA")`, `objective("bridge")` and `trigger("ambush")` give
objects with fields and methods:

```
let a = unit("ALPHA")
if (a != null && !a.isDestroyed) {
    a.say("Moving to the bridge.")
    print(a.callsign + " at " + a.grid)
}
objective("bridge").complete()
```

They give `null` when there is no such thing, so check before using the result when unsure.
Positions are written `pos(x, y)` in map metres from the top left.

## Waiting

`sleep(seconds)` waits mission time (it stands still while the clock is paused);
`sleepReal(seconds)` waits real time. `showDialog(text, {wait: true})` waits until the player
closes the dialog. A script that waits goes on from where it was, in loops and functions too.

## Events

Write a function with an event's name in the mission script and it runs each time the event
happens. It gets the values listed:

```
let losses = 0
function onUnitDestroyed(unit) {
    if (unit.side == "friend") {
        losses++
        if (losses >= 3) { objective("keep_force").fail() }
    }
}
function onTimer(name) {
    if (name == "reinforcements") { radio("Reinforcements are on their way.") }
}
setTimer("reinforcements", 600)
```

## Mistakes

The editor checks scripts as you type: a red line has a mistake, and hovering it shows what.
Unknown names, functions given the wrong number of values and objectives that are not in the
briefing are all caught before the mission runs. A mistake that only shows while running
(using `null` as a unit, say) stops that script and is written to the game log with its line.
"""


## The reference of [param host]'s docs as Markdown.
static func functions_text(host: ScriptHost) -> String:
	var out := PackedStringArray(["# Reference", ""])
	out.append("## Functions and values")
	for group in GROUPS:
		out.append("")
		out.append("### " + group)
		out.append("")
		for name: String in _sorted(host.docs.keys()):
			var d: ScriptDoc = host.docs[name]
			if d.group == group:
				out.append(_entry(d))
	out.append("")
	out.append("## Objects")
	for type in TYPES:
		out.append("")
		out.append("### " + type)
		out.append("")
		for d: ScriptDoc in host.types.get(type, []):
			out.append(_entry(d, type))
	out.append("")
	out.append("## Events")
	out.append("")
	out.append("Write `function <name>(<values>) { ... }` in the mission script.")
	for group in EVENT_GROUPS:
		out.append("")
		out.append("### " + group)
		out.append("")
		for name: String in host.events:
			var d := host.events[name]
			if d.group == group:
				out.append("- `%s(%s)`: %s" % [d.name, d.params, d.help])
	return "\n".join(out) + "\n"


## The whole documentation (guide and reference) as Markdown.
static func markdown() -> String:
	return GUIDE + "\n" + functions_text(MissionHost.new())


static func _entry(d: ScriptDoc, type := "") -> String:
	var name := d.signature() if type == "" or type in ["Math", "Object"] else ".%s" % d.signature()
	if type in ["Math", "Object"]:
		name = "%s.%s" % [type, d.signature()]
	var line := "- `%s`" % name
	if d.returns != "":
		line += " → %s" % d.returns
	line += ": " + d.help
	if d.example != "":
		line += " Example: `%s`" % d.example
	return line


static func _sorted(names: Array) -> Array:
	var out := names.duplicate()
	out.sort()
	return out

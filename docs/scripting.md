# Scenario scripting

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

# Reference

## Functions and values

### Language

- `Math` → Math: Numbers and chance: Math.floor(x), Math.random(), ...
- `Number(value)` → number: The text as a number ("12.5" -> 12.5); 0 if not.
- `Object` → Object: Object.keys(o) and Object.values(o): what is in an object.
- `String(value)` → text: The value as text. Example: `String(42)`
- `pos(x, y)` → Position: A map position, in metres from the map's top left. Example: `pos(1200, 800)`
- `print(value...)`: Write the values to the game log. Example: `print("Alpha has", unit("ALPHA").strength)`

### Mission

- `endMission()`: End the mission now; the outcome follows the objectives.
- `isRunning()` → true/false: True while the mission clock runs.
- `missionState()` → text: Where the mission is: "init" (before the clock first runs), "running", "paused" or "completed".
- `objective(id)` → Objective or null: The briefing objective with this id. Example: `objective("bridge").complete()`
- `objectives()` → list of Objective: Every briefing objective.
- `thisTrigger` → Trigger: The trigger whose box is running (in a trigger's boxes).
- `time()` → number: Mission seconds since the start. Example: `if (time() > 600) { ... }`
- `timeScale()` → number: How fast the clock runs (1 is real time).
- `trigger(id)` → Trigger or null: The trigger with this id. Example: `trigger("ambush").activate()`

### Units

- `findUnitByRole(role)` → Unit or null: The first player unit with this deployment role. Example: `findUnitByRole("RECON")`
- `unit(callsignOrId)` → Unit or null: The unit with this callsign or id. Example: `unit("ALPHA").strength`
- `units(side?)` → list of Unit: Every unit still in the fight on a side ("any" by default). Example: `for (let u of units("enemy")) { ... }`
- `unitsInArea(side, center, size, shape?)` → list of Unit: Units of a side in a box (shape "rect", size pos(width, height)) or circle (shape "circle", diameter the larger side). Example: `unitsInArea("enemy", pos(1000, 1000), pos(400, 400))`

### Radio and dialogs

- `lastRadio()` → text: The player's last transmission in small letters; "" once every trigger has seen it. Example: `if (lastRadio().includes("radio check")) { ... }`
- `radio(text)`: HQ says the text on the radio net. A unit speaks with unit(...).say(text). Example: `radio("All units, hold your positions.")`
- `showDialog(text, options?)`: Show a message. Options: {pause: true} stops the clock while it is up, {wait: true} holds the script until it is closed, {at: pos(x, y)} points it at the map, {pointAt: "%Radio"} at a table item. Example: `showDialog("Welcome!", {pause: true, wait: true})`

### Player actions

- `artilleryCalls()` → number: Fire missions the player had confirmed.
- `bridgesBuilt()` → number: Bridges the player's engineers finished.
- `counterCount()` → number: Unit counters the player placed on the table.
- `drawingCount()` → number: Strokes the player drew on the map.

### Commanders

- `addCommanderArea(side, kind, center, radius?, name?)` → true/false: Give a side's commander an area: kind "hold", "take" or "fall_back"; radius in metres (200). Example: `addCommanderArea("enemy", "take", pos(2400, 1800), 300)`
- `clearCommanderAreas(side, kind?)`: Remove a side's commander areas (of one kind, or all). Example: `clearCommanderAreas("enemy")`
- `setPosture(side, posture)` → true/false: Set a side's commander posture: side "friend" or "enemy", posture "defend", "attack", "delay" or "screen". Example: `setPosture("enemy", "attack")`

### Waits and timers

- `clearTimer(name)`: Stop the timer. Example: `clearTimer("reinforcements")`
- `setTimer(name, seconds, repeat?)`: Call onTimer(name) in the mission script after this many mission seconds (again and again with repeat true). Example: `setTimer("reinforcements", 300)`
- `sleep(seconds)`: Wait this many mission seconds, then go on. Example: `sleep(30)`
- `sleepReal(seconds)`: Wait this many real seconds, also while the clock stands. Example: `sleepReal(2)`

## Objects

### Unit

- `.id` → text: The unit's id in the scenario.
- `.callsign` → text: Its callsign, e.g. "ALPHA".
- `.title` → text: What kind of unit it is, e.g. "Rifle Platoon".
- `.side` → text: "friend" or "enemy".
- `.playable` → true/false: True for the player's own units.
- `.role` → text: Its deployment role, e.g. "RECON".
- `.position` → Position: Where it is.
- `.grid` → text: Its 6-digit grid reference.
- `.strength` → number: Soldiers or vehicles left.
- `.isDestroyed` → true/false: True once it is destroyed or has surrendered.
- `.inCombat` → true/false: True while it sees an enemy.
- `.morale` → text: "steady", "shaken" or "broken".
- `.fuel` → number: Fuel left, in percent.
- `.gridRef(digits)` → text: Its grid reference with 6, 8 or 10 digits.
- `.say(text)`: The unit says the text on the radio, in its own voice.
- `.setFuel(percent)`: Set its fuel, 0 to 100.
- `.distanceTo(unitOrPosition)` → number: Metres to another unit or a position.
- `.giveToCommander()` → true/false: Hand it to its side's commander now; its remaining tasks are dropped.
- `.takeFromCommander()` → true/false: Take it from its side's commander; it holds where it is.

### Objective

- `.id` → text: The objective's id in the briefing.
- `.title` → text: Its text in the briefing.
- `.state` → text: "pending", "completed" or "failed".
- `.complete()`: Mark it completed.
- `.fail()`: Mark it failed.
- `.reset()`: Mark it pending again.

### Trigger

- `.id` → text: The trigger's id.
- `.title` → text: Its title.
- `.isActive` → true/false: True while it is active.
- `.center` → Position: The middle of its area.
- `.size` → Position: Its area's width and height (a circle's diameter is the larger).
- `.shape` → text: "rect" or "circle".
- `.unitsInside(side?)` → list of Unit: Units of a side ("any" by default) in its area.
- `.countInside(side?)` → number: How many units of a side are in its area.
- `.contains(unitOrPosition)` → true/false: True if the unit or position is in its area.
- `.activate()` → true/false: Activate it now, whatever its condition (once, if it runs once).

### Position

- `.x` → number: Metres east from the map's left edge.
- `.y` → number: Metres south from the map's top edge.
- `.distanceTo(position)` → number: Metres to the other position.

### List

- `.length` → number: How many items.
- `.push(item...)` → the new length: Add items at the end.
- `.pop()` → the item, or null: Take the last item off.
- `.shift()` → the item, or null: Take the first item off.
- `.unshift(item)` → the new length: Add an item at the start.
- `.includes(item)` → true/false: True if the list holds the item.
- `.indexOf(item)` → number: Where the item is, -1 if it is not there.
- `.slice(start, end?)` → list: A copy of the items from start up to (not with) end.
- `.splice(start, count?)` → list: Take count items (all to the end) out from start.
- `.join(separator?)` → text: The items as one text, "," between them by default.
- `.reverse()` → the list: Turn the list around, in place.
- `.sort()` → the list: Sort numbers or texts, in place.
- `.concat(list)` → list: A new list: this one, then the other.

### Text

- `.length` → number: How many letters.
- `.toUpperCase()` → text: The text in capitals.
- `.toLowerCase()` → text: The text in small letters.
- `.includes(part)` → true/false: True if the text holds the part.
- `.startsWith(part)` → true/false: True if the text starts with the part.
- `.endsWith(part)` → true/false: True if the text ends with the part.
- `.indexOf(part)` → number: Where the part starts, -1 if it is not there.
- `.slice(start, end?)` → text: The letters from start up to (not with) end.
- `.split(separator)` → list: The pieces between the separators.
- `.trim()` → text: The text without spaces at either end.
- `.replace(part, with)` → text: The text with every part replaced.

### Math

- `Math.PI` → number: 3.14159...
- `Math.floor(x)` → number: The whole number at or below x.
- `Math.ceil(x)` → number: The whole number at or above x.
- `Math.round(x)` → number: x rounded to the nearest whole number.
- `Math.abs(x)` → number: x without its sign.
- `Math.sqrt(x)` → number: The square root of x.
- `Math.pow(x, power)` → number: x to the power.
- `Math.min(x...)` → number: The smallest of the numbers.
- `Math.max(x...)` → number: The largest of the numbers.
- `Math.clamp(x, low, high)` → number: x kept between low and high.
- `Math.random()` → number: A random number from 0 up to 1.
- `Math.randomInt(low, high)` → number: A random whole number from low to high (both may come).

### Object

- `Object.keys(object)` → list: The object's keys.
- `Object.values(object)` → list: The object's values.

## Events

Write `function <name>(<values>) { ... }` in the mission script.

### Mission flow

- `onMissionStart()`: The mission clock runs for the first time.
- `onMissionEnd()`: The mission ends (it cannot wait any more).
- `onTimer(name)`: A timer set with setTimer went off.
- `onObjectiveCompleted(objective)`: An objective was completed.
- `onObjectiveFailed(objective)`: An objective failed.
- `onTriggerActivated(trigger)`: A trigger activated.
- `onTriggerDeactivated(trigger)`: A trigger deactivated.

### Units

- `onUnitDestroyed(unit)`: A unit was destroyed.
- `onUnitSurrendered(unit)`: A unit surrendered.
- `onUnitDamaged(unit, casualties, attacker)`: A unit lost soldiers or vehicles; attacker may be null.
- `onMoraleChanged(unit, morale)`: A unit's morale changed to "steady", "shaken" or "broken".
- `onContactGained(observer, target)`: A unit spotted an enemy.
- `onContactLost(observer, target)`: A unit lost sight of an enemy.
- `onUnitArrived(unit)`: A unit reached where it was sent.
- `onUnitBlocked(unit)`: A unit could not find a way to where it was sent.

### Supplies and fire

- `onAmmoChanged(unit, ammo, level)`: A unit's ammunition (e.g. "TANK_GUN") is now "ok", "low", "critical" or "empty".
- `onFuelChanged(unit, level)`: A unit's fuel is now "ok", "low", "critical" or "empty".
- `onResupplyFinished(supplier, receiver)`: A supply unit finished resupplying another unit.
- `onSupplierEmpty(supplier)`: A supply unit ran out.
- `onFireMission(unit, target)`: A fire mission was confirmed: the unit firing and the target position.
- `onRoundsLanded(unit, target)`: A fire mission's rounds landed (splash).
- `onEngineerTaskDone(unit, task, succeeded)`: Engineers finished a task: "mine", "demolition", "bridge" or "clear".

### Player actions

- `onRadio(text)`: The player sent a radio message (in small letters).
- `onDrawing(count)`: The player drew on the map; count is the strokes there now.
- `onCounterPlaced(count)`: The player placed a unit counter; count is the counters now.
- `onDialogClosed(text)`: The player closed a dialog; text is what it said.

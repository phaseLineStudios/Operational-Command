# Scenario scripting help

Made from src/data/script_docs; edit those files, not these.

Start here: [Start here](start.md)

## Getting started
- [What is a script?](lessons/01_what_is_a_script.md): A script is a list of instructions for the game, written as text. The game reads the instructions from top to bottom and does what they say.
- [Your first trigger](lessons/02_first_trigger.md): Let us make HQ call the player when one of their units reaches a crossroads.
- [Values and variables](lessons/03_values_and_variables.md): Scripts work with **values**. There are only a few kinds:
- [Conditions: asking yes-or-no questions](lessons/04_conditions.md): Many things in a script depend on a question: *has ten minutes passed? is Alpha still alive? are there enemies in the town?* The answer is always `true` or `false`.
- [Making decisions: if and else](lessons/05_if_else.md): `if` runs some lines only when a condition is true:
- [The mission script](lessons/06_mission_script.md): Every scenario has one **mission script** (in the scenario editor: Attributes ▸ Mission Script). It is a script for the whole mission, and it is special in three ways.
- [Functions](lessons/07_functions.md): A **function** is a named instruction. You have already used many: radio, sleep, time. This lesson shows how they work, and how to make your own.
- [Units, objectives and triggers: objects](lessons/08_objects.md): Some functions give back not a number or a text but a whole **thing** from the game: a unit, an objective, a trigger. These are called **objects**. An object has **fields** (facts you can read) and **methods** (things you can tell it to do). You reach both with a dot `.`.
- [Lists and loops](lessons/09_lists_and_loops.md): ## Lists
- [Waiting and timing](lessons/10_waiting.md): Missions are about timing. There are three ways to make something happen later.
- [Reacting to the game: events](lessons/11_events.md): Things happen in a battle: units are destroyed, objectives are taken, the player calls on the radio. Your script can react to each of them with an **event handler**: a function in the mission script whose name is the event's name.
- [When something is wrong](lessons/12_mistakes.md): Everyone makes mistakes when writing scripts. The game helps you find them.
- [Cheat sheet](lessons/13_cheat_sheet.md): Everything about the language on one page.

## Recipes
- [A step-by-step tutorial](recipes/tutorial_steps.md): Show messages one after another, and wait for the player to do each step.
- [Enemy reinforcements after a while](recipes/reinforcements_after_time.md): After fifteen minutes the enemy commander goes over to the attack and heads for the town.
- [Fail after too many losses](recipes/count_losses.md): Count how many of the player's units are lost; after three, the mission fails.
- [Fail an objective when a unit is lost](recipes/fail_if_unit_lost.md): The convoy must survive. If the unit with the callsign CONVOY is destroyed or surrenders, the objective fails.
- [Hold an area for some time](recipes/hold_for_time.md): The objective is done once the player has held the town for ten minutes without a break.
- [Radio message when the player reaches a place](recipes/radio_when_area_entered.md): HQ speaks the moment one of the player's units enters an area.
- [React to something the player says](recipes/radio_keyword.md): Answer when the player asks for something on the radio.
- [Report the first enemy contact](recipes/first_contact.md): The first time any player unit spots the enemy, HQ reacts, but only once.
- [Warn when a unit runs low on ammunition](recipes/low_ammo_warning.md): A player unit calls for resupply when one of its ammunition types is nearly gone.
- [Win when the enemy is driven out](recipes/win_when_area_cleared.md): The mission ends in victory once the player's units are in the town and no enemy is left there.

## Functions

### Mission

- [endMission()](functions/endMission.md): End the mission now; the outcome follows the objectives.
- [isRunning()](functions/isRunning.md): True while the mission clock runs.
- [missionState()](functions/missionState.md): Where the mission is: "init" (before the clock first runs), "running", "paused" or "completed".
- [objective()](functions/objective.md): The briefing objective with this id.
- [objectives()](functions/objectives.md): Every briefing objective.
- [thisTrigger](functions/thisTrigger.md): The trigger whose box is running (in a trigger's boxes).
- [time()](functions/time.md): Mission seconds since the start.
- [timeScale()](functions/timeScale.md): How fast the clock runs (1 is real time).
- [trigger()](functions/trigger.md): The trigger with this id.

### Units

- [findUnitByRole()](functions/findUnitByRole.md): The first player unit with this deployment role.
- [unit()](functions/unit.md): The unit with this callsign or id.
- [units()](functions/units.md): Every unit still in the fight on a side ("any" by default).
- [unitsInArea()](functions/unitsInArea.md): Units of a side in a box (shape "rect", size pos(width, height)) or circle (shape "circle", diameter the larger side).

### Radio and dialogs

- [isJammed()](functions/isJammed.md): True while the radio net is jammed.
- [jamRadio()](functions/jamRadio.md): Jam the radio net: orders are lost in the noise and calls wait. 0 ends it.
- [lastRadio()](functions/lastRadio.md): The player's last transmission in small letters; "" once every trigger has seen it.
- [radio()](functions/radio.md): HQ says the text on the radio net. Options: {from: "RANGE CONTROL"} names another station, {voice: "norman"} speaks in another voice. A unit speaks with unit(...).say(text).
- [showDialog()](functions/showDialog.md): Show a message. Options: {pause: true} stops the clock while it is up, {wait: true} holds the script until it is closed, {at: pos(x, y)} points it at the map, {pointAt: "%Radio"} at a table item.

### Sounds

- [playSound()](functions/playSound.md): Play a sound from the game's audio folder, named without folder or ending. Options: {loop: true} repeats it until stopSound, {volume: -6} in decibels.
- [playSound3D()](functions/playSound3D.md): Play a sound from a direction outside the tent: azimuth in degrees (0 north, 90 east), elevation in degrees above the horizon, distance in metres (further is quieter and duller). Options as playSound.
- [stopSound()](functions/stopSound.md): Stop a sound playSound or playSound3D started.

### Map

- [destroyBridge()](functions/destroyBridge.md): Destroy the bridges within 60 m of the position, as if blown: a road loses its stretch over the water. True if there was a bridge.

### Waits and timers

- [clearTimer()](functions/clearTimer.md): Stop the timer.
- [setTimer()](functions/setTimer.md): Call onTimer(name) in the mission script after this many mission seconds (again and again with repeat true).
- [sleep()](functions/sleep.md): Wait this many mission seconds, then go on.
- [sleepReal()](functions/sleepReal.md): Wait this many real seconds, also while the clock stands.

### Player actions

- [artilleryCalls()](functions/artilleryCalls.md): Fire missions the player had confirmed.
- [bridgesBuilt()](functions/bridgesBuilt.md): Bridges the player's engineers finished.
- [cameraMoved()](functions/cameraMoved.md): Metres the player moved the view over the table (W A S D keys); 1 is a short move.
- [cameraZooms()](functions/cameraZooms.md): Times the player zoomed the view in or out.
- [counterCount()](functions/counterCount.md): Unit counters the player placed on the table.
- [drawingCount()](functions/drawingCount.md): Strokes the player drew on the map.

### Commanders

- [addCommanderArea()](functions/addCommanderArea.md): Give a side's commander an area: kind "hold", "take" or "fall_back"; radius in metres (200).
- [clearCommanderAreas()](functions/clearCommanderAreas.md): Remove a side's commander areas (of one kind, or all).
- [setPosture()](functions/setPosture.md): Set a side's commander posture: side "friend" or "enemy", posture "defend", "attack", "delay" or "screen".

### Language

- [Number()](functions/Number.md): The text as a number ("12.5" -> 12.5); 0 if not.
- [pos()](functions/pos.md): A map position, in metres from the map's top left.
- [print()](functions/print.md): Write the values to the game log.
- [String()](functions/String.md): The value as text.

## Objects

### Unit

- [Unit](objects/Unit.md): A unit on the map: a platoon, a tank section, a supply truck. You get one from unit, units, unitsInArea, Trigger.unitsInside or from events such as onUnitDestroyed.
- [Unit.dismount()](methods/Unit.dismount.md): Its troops get out and stay on foot until mountUp().
- [Unit.distanceTo()](methods/Unit.distanceTo.md): Metres to another unit or a position.
- [Unit.giveToCommander()](methods/Unit.giveToCommander.md): Hand it to its side's commander now; its remaining tasks are dropped.
- [Unit.gridRef()](methods/Unit.gridRef.md): Its grid reference with 6, 8 or 10 digits.
- [Unit.mountUp()](methods/Unit.mountUp.md): Its troops get in where there is room, until it next moves.
- [Unit.removeMiles()](methods/Unit.removeMiles.md): Take off its MILES gear: from now on it fires live rounds.
- [Unit.resetMiles()](methods/Unit.resetMiles.md): The umpire puts it back in the exercise: its MILES hits are cleared.
- [Unit.say()](methods/Unit.say.md): The unit says the text on the radio, in its own voice.
- [Unit.setAmmo()](methods/Unit.setAmmo.md): Set every kind of ammunition it carries, 0 to 100.
- [Unit.setFuel()](methods/Unit.setFuel.md): Set its fuel, 0 to 100.
- [Unit.takeFromCommander()](methods/Unit.takeFromCommander.md): Take it from its side's commander; it holds where it is.
- [Unit.withdraw()](methods/Unit.withdraw.md): Take it off the map: it leaves the mission (an exercise enemy sent home).

### Objective

- [Objective](objects/Objective.md): An objective from the scenario's briefing. You get one from objective (by its id) or objectives (all of them), and from the events onObjectiveCompleted and onObjectiveFailed.
- [Objective.complete()](methods/Objective.complete.md): Mark it completed.
- [Objective.fail()](methods/Objective.fail.md): Mark it failed.
- [Objective.reset()](methods/Objective.reset.md): Mark it pending again.

### Trigger

- [Trigger](objects/Trigger.md): A trigger from the scenario: an area on the map with a condition and scripts. You get one from trigger (by its id), from `thisTrigger` inside its own boxes (see thisTrigger), and from the events onTriggerActivated and onTriggerDeactivated.
- [Trigger.activate()](methods/Trigger.activate.md): Activate it now, whatever its condition (once, if it runs once).
- [Trigger.contains()](methods/Trigger.contains.md): True if the unit or position is in its area.
- [Trigger.countInside()](methods/Trigger.countInside.md): How many units of a side are in its area.
- [Trigger.unitsInside()](methods/Trigger.unitsInside.md): Units of a side ("any" by default) in its area.

### Position

- [Position](objects/Position.md): A point on the map, in metres: `x` from the map's left edge, `y` from its top edge. Make one with pos; units, triggers and fire missions give them too (`unit("ALPHA").position`, `thisTrigger.center`).
- [Position.distanceTo()](methods/Position.distanceTo.md): Metres to the other position.

### List

- [List](objects/List.md): A list holds values in order. Write one with square brackets; many functions give lists back, like units and objectives.
- [List.concat()](methods/List.concat.md): A new list: this one, then the other.
- [List.includes()](methods/List.includes.md): True if the list holds the item.
- [List.indexOf()](methods/List.indexOf.md): Where the item is, -1 if it is not there.
- [List.join()](methods/List.join.md): The items as one text, "," between them by default.
- [List.pop()](methods/List.pop.md): Take the last item off.
- [List.push()](methods/List.push.md): Add items at the end.
- [List.reverse()](methods/List.reverse.md): Turn the list around, in place.
- [List.shift()](methods/List.shift.md): Take the first item off.
- [List.slice()](methods/List.slice.md): A copy of the items from start up to (not with) end.
- [List.sort()](methods/List.sort.md): Sort numbers or texts, in place.
- [List.splice()](methods/List.splice.md): Take count items (all to the end) out from start.
- [List.unshift()](methods/List.unshift.md): Add an item at the start.

### Text

- [Text](objects/Text.md): Any text value, like `"ALPHA"` or what the player said on the radio. Write text between double `"..."` or single `'...'` quote marks. `+` joins texts.
- [Text.endsWith()](methods/Text.endsWith.md): True if the text ends with the part.
- [Text.includes()](methods/Text.includes.md): True if the text holds the part.
- [Text.indexOf()](methods/Text.indexOf.md): Where the part starts, -1 if it is not there.
- [Text.replace()](methods/Text.replace.md): The text with every part replaced.
- [Text.slice()](methods/Text.slice.md): The letters from start up to (not with) end.
- [Text.split()](methods/Text.split.md): The pieces between the separators.
- [Text.startsWith()](methods/Text.startsWith.md): True if the text starts with the part.
- [Text.toLowerCase()](methods/Text.toLowerCase.md): The text in small letters.
- [Text.toUpperCase()](methods/Text.toUpperCase.md): The text in capitals.
- [Text.trim()](methods/Text.trim.md): The text without spaces at either end.

### Math

- [Math](objects/Math.md): `Math` holds number functions: rounding, the smallest or largest of several numbers, random numbers. Write `Math.` and the function's name:
- [Math.abs()](methods/Math.abs.md): x without its sign.
- [Math.ceil()](methods/Math.ceil.md): The whole number at or above x.
- [Math.clamp()](methods/Math.clamp.md): x kept between low and high.
- [Math.floor()](methods/Math.floor.md): The whole number at or below x.
- [Math.max()](methods/Math.max.md): The largest of the numbers.
- [Math.min()](methods/Math.min.md): The smallest of the numbers.
- [Math.pow()](methods/Math.pow.md): x to the power.
- [Math.random()](methods/Math.random.md): A random number from 0 up to 1.
- [Math.randomInt()](methods/Math.randomInt.md): A random whole number from low to high (both may come).
- [Math.round()](methods/Math.round.md): x rounded to the nearest whole number.
- [Math.sqrt()](methods/Math.sqrt.md): The square root of x.

### Object

- [Object](objects/Object.md): Objects you make yourself with curly brackets hold named values:
- [Object.keys()](methods/Object.keys.md): The object's keys.
- [Object.values()](methods/Object.values.md): The object's values.

## Events

### Mission flow

- [onMissionEnd](events/onMissionEnd.md): The mission ends (it cannot wait any more).
- [onMissionStart](events/onMissionStart.md): The mission clock runs for the first time.
- [onObjectiveCompleted](events/onObjectiveCompleted.md): An objective was completed.
- [onObjectiveFailed](events/onObjectiveFailed.md): An objective failed.
- [onTimer](events/onTimer.md): A timer set with setTimer went off.
- [onTriggerActivated](events/onTriggerActivated.md): A trigger activated.
- [onTriggerDeactivated](events/onTriggerDeactivated.md): A trigger deactivated.

### Units

- [onContactGained](events/onContactGained.md): A unit spotted an enemy.
- [onContactLost](events/onContactLost.md): A unit lost sight of an enemy.
- [onMilesKill](events/onMilesKill.md): MILES hits put a unit out of the exercise; shooter fired the last hit.
- [onMoraleChanged](events/onMoraleChanged.md): A unit's morale changed to "steady", "shaken" or "broken".
- [onUnitArrived](events/onUnitArrived.md): A unit reached where it was sent.
- [onUnitBlocked](events/onUnitBlocked.md): A unit could not find a way to where it was sent.
- [onUnitDamaged](events/onUnitDamaged.md): A unit lost soldiers or vehicles; attacker may be null.
- [onUnitDestroyed](events/onUnitDestroyed.md): A unit was destroyed.
- [onUnitJoined](events/onUnitJoined.md): A held-back unit joined the mission.
- [onUnitSurrendered](events/onUnitSurrendered.md): A unit surrendered.

### Supplies and fire

- [onAmmoChanged](events/onAmmoChanged.md): A unit's ammunition (e.g. "TANK_GUN") is now "ok", "low", "critical" or "empty".
- [onEngineerTaskDone](events/onEngineerTaskDone.md): Engineers finished a task: "mine", "demolition", "bridge" or "clear".
- [onFireMission](events/onFireMission.md): A fire mission was confirmed: the unit firing and the target position.
- [onFuelChanged](events/onFuelChanged.md): A unit's fuel is now "ok", "low", "critical" or "empty".
- [onResupplyFinished](events/onResupplyFinished.md): A supply unit finished resupplying another unit.
- [onRoundsLanded](events/onRoundsLanded.md): A fire mission's rounds landed (splash).
- [onSupplierEmpty](events/onSupplierEmpty.md): A supply unit ran out.

### Player actions

- [onCounterPlaced](events/onCounterPlaced.md): The player placed a unit counter; count is the counters now.
- [onDialogClosed](events/onDialogClosed.md): The player closed a dialog; text is what it said.
- [onDrawing](events/onDrawing.md): The player drew on the map; count is the strokes there now.
- [onRadio](events/onRadio.md): The player sent a radio message (in small letters).

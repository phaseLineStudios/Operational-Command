# The mission script

Every scenario has one **mission script** (in the scenario editor: Attributes ▸ Mission
Script). It is a script for the whole mission, and it is special in three ways.

## 1. It runs once at the start

Lines at the top level of the mission script run once, when the mission loads (before the
player even starts the clock). Use it to set things up:

```
radio("HQ to all units: radio check. Stand by for orders.")
setTimer("enemy_attack", 900)   // in 15 minutes, call onTimer("enemy_attack")
```

## 2. Its variables are shared by every trigger

A variable made with `let` at the top level of the mission script is a **global**: every
trigger box can read it and change it. This is how triggers talk to each other:

```
// mission script
let bridge_taken = false
```

Then in one trigger's **When it fires** box:

```
bridge_taken = true
```

And in another trigger's **Condition** box:

```
return bridge_taken && time() > 300
```

## 3. Its functions can be used everywhere

Write a function once in the mission script and call it from any trigger box. Functions are
explained in [Functions](../lessons/07_functions.md):

```
// mission script
function warnAll(text) {
    radio("All units, all units: " + text)
}
```

Any trigger box can now say `warnAll("enemy armour to the north")`.

## Events

The mission script is also where you react to things happening in the game, by writing a
function with an event's name. For example, this runs every time a unit is destroyed:

```
function onUnitDestroyed(unit) {
    radio(unit.callsign + " is gone.")
}
```

Lesson [Reacting to the game: events](../lessons/11_events.md) explains this.

**Next:** [Functions](../lessons/07_functions.md).
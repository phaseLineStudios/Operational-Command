# Units, objectives and triggers: objects

Some functions give back not a number or a text but a whole **thing** from the game: a unit,
an objective, a trigger. These are called **objects**. An object has **fields** (facts you can
read) and **methods** (things you can tell it to do). You reach both with a dot `.`.

## Fields: reading facts

```
let alpha = unit("ALPHA")          // find the unit with the callsign ALPHA
print(alpha.strength)               // how many men or vehicles it has left
print(alpha.morale)                 // "steady", "shaken" or "broken"
print(alpha.grid)                   // where it is, as a grid reference
```

`unit("ALPHA")` gives back a [Unit](../objects/Unit.md) object. `alpha.strength` reads its `strength` field.

## Methods: telling it to do something

A method is a function that belongs to an object. It is written after a dot, with brackets:

```
unit("ALPHA").say("Alpha in position.")   // the unit speaks on the radio
objective("bridge").complete()            // mark the objective done
trigger("ambush").activate()              // fire another trigger now
```

## The objects you will meet

| Object | You get one from | Good for |
|---|---|---|
| [Unit](../objects/Unit.md) | [unit()](../functions/unit.md), [units()](../functions/units.md), events | strength, position, morale; making units speak |
| [Objective](../objects/Objective.md) | [objective()](../functions/objective.md), [objectives()](../functions/objectives.md) | completing and failing briefing objectives |
| [Trigger](../objects/Trigger.md) | [trigger()](../functions/trigger.md), `thisTrigger` | asking what is inside a trigger's area |
| [Position](../objects/Position.md) | [pos()](../functions/pos.md), `unit.position` | points on the map, distances |

Each object's page lists all its fields and methods.

## thisTrigger

Inside a trigger's own boxes, `thisTrigger` is that trigger. It saves typing its id:

```
// Condition: fire when at least three enemy units are in this trigger's area
return thisTrigger.countInside("enemy") >= 3
```

## When there is nothing: null

If you ask for something that does not exist, for example `unit("ZULU")` when there is no
unit with that callsign, you get `null`: *nothing*. Reading a field of nothing is a mistake
that stops the script:

```wrong
unit("ZULU").strength   // stops: "cannot read .strength of null"
```

When you are not sure a thing exists, check first:

```
let zulu = unit("ZULU")
if (zulu != null) {
    zulu.say("Zulu here.")
}
```

> **Tip:** a destroyed unit still exists: `unit("ALPHA")` keeps working after Alpha is lost.
> Check `unit("ALPHA").isDestroyed` to know.

**Next:** [Lists and loops](../lessons/09_lists_and_loops.md).
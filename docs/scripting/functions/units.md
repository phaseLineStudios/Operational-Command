# units()

*Units*

Every unit still in the fight on a side ("any" by default).

## How to write it

```syntax
units(side?)
```

**Gives back:** list of [Unit](../objects/Unit.md)

## What it does

Gives back a [List](../objects/List.md) of every unit still in the fight on one side. Destroyed units and units
that surrendered are left out.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| side | text, may be left out | `"friend"`, `"enemy"`, `"player"` (the player's own units) or `"any"` (the default) |

`"friend"` is everyone on the player's side, `"player"` only the units the player commands.

## Examples

### Example 1: how many enemies are left?

```
let left = units("enemy").length
radio("Intel estimates " + left + " enemy units remaining.")
```

### Example 2: every player unit reports

```
for (let u of units("player")) {
    u.say(u.callsign + ", strength " + u.strength + ".")
    sleep(3)
}
```

- The loop runs once per player unit; `u` is that unit.
- [sleep()](../functions/sleep.md) spaces the reports out.

### Example 3: win when the enemy is gone

```
// Condition
return units("enemy").length == 0
```

## See also

[unit()](../functions/unit.md), [unitsInArea()](../functions/unitsInArea.md), [Trigger.unitsInside()](../methods/Trigger.unitsInside.md), [List](../objects/List.md)
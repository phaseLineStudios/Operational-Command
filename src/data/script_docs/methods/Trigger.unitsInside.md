## What it does

Gives back a [[List]] of the units of one side inside the trigger's area that are still in
the fight.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| side | text, may be left out | `"friend"`, `"enemy"`, `"player"` or `"any"` (the default) |

## Examples

### Example 1: who arrived?

```
for (let u of thisTrigger.unitsInside("player")) {
    u.say(u.callsign + " at the rally point.")
}
```

### Example 2: the strongest enemy in the town

```
let strongest = null
for (let u of trigger("town").unitsInside("enemy")) {
    if (strongest == null || u.strength > strongest.strength) {
        strongest = u
    }
}
```

## See also

[[Trigger.countInside]], [[unitsInArea]]

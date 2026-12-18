## What it does

Gives back `true` if a unit or a position is inside the trigger's area.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| unitOrPosition | [[Unit]] or [[Position]] | what to check |

## Examples

### Example 1: is Alpha in the town?

```
if (trigger("town").contains(unit("ALPHA"))) {
    radio("Alpha, you are in the town. Clear it house by house.")
}
```

### Example 2: did the rounds land in the area?

```
function onRoundsLanded(unit, target) {
    if (trigger("town").contains(target)) {
        radio("Careful, rounds are landing in the town!")
    }
}
```

## See also

[[Trigger.unitsInside]], [[Unit.distanceTo]]

## What it does

Gives back how many units of one side are inside the trigger's area (not counting destroyed
or surrendered ones).

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| side | text, may be left out | `"friend"`, `"enemy"`, `"player"` or `"any"` (the default) |

## Examples

### Example 1: the area is clear

```
// Condition
return thisTrigger.countInside("enemy") == 0
```

### Example 2: outnumbered

```
// Condition
return thisTrigger.countInside("enemy") > thisTrigger.countInside("friend")
```

## See also

[[Trigger.unitsInside]], [[win_when_area_cleared]]

# clearCommanderAreas()

*Commanders*

Remove a side's commander areas (of one kind, or all).

## How to write it

```syntax
clearCommanderAreas(side, kind?)
```

## What it does

Removes a side commander's areas: all of them, or only those of one kind.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| side | text | `"enemy"` or `"friend"` |
| kind | text, may be left out | `"hold"`, `"take"` or `"fall_back"`; all kinds if left out |

## Examples

### Example 1: a new plan

```
clearCommanderAreas("enemy", "hold")
addCommanderArea("enemy", "take", trigger("bridge_area").center)
setPosture("enemy", "attack")
```

## See also

[addCommanderArea()](../functions/addCommanderArea.md), [setPosture()](../functions/setPosture.md)
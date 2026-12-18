# addCommanderArea()

*Commanders*

Give a side's commander an area: kind "hold", "take" or "fall_back"; radius in metres (200).

## How to write it

```syntax
addCommanderArea(side, kind, center, radius?, name?)
```

**Gives back:** true/false

## What it does

Gives a side's computer commander an area to care about: a place to **hold**, to **take**,
or to **fall back** to. The commander replans with it at once.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| side | text | `"enemy"` or `"friend"` |
| kind | text | `"hold"`, `"take"` or `"fall_back"` |
| center | [Position](../objects/Position.md) | the middle of the area |
| radius | number, may be left out | its size in metres (200 if left out) |
| name | text, may be left out | a name, for your own overview |

**Gives back** `true` if it worked, `false` if the side has no commander or the kind is
misspelled.

## Examples

### Example 1: the enemy goes for the town

```
addCommanderArea("enemy", "take", trigger("town").center, 400, "Town")
setPosture("enemy", "attack")
```

- `trigger("town").center` is the middle of the trigger called *town*.

### Example 2: a fallback line

```
addCommanderArea("enemy", "fall_back", pos(5200, 900), 300)
```

## See also

[setPosture()](../functions/setPosture.md), [clearCommanderAreas()](../functions/clearCommanderAreas.md), [Enemy reinforcements after a while](../recipes/reinforcements_after_time.md)
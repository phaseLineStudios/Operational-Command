# pos()

*Language*

A map position, in metres from the map's top left.

## How to write it

```syntax
pos(x, y)
```

**Gives back:** [Position](../objects/Position.md)

## What it does

Makes a [Position](../objects/Position.md): a point on the map, in metres. `x` counts from the map's left edge to
the right (east), `y` from the top edge down (south).

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| x | number | metres from the left edge |
| y | number | metres from the top edge |

## Examples

### Example 1: point a message at a spot

```
showDialog("Enemy observation post here.", {at: pos(3150, 2200)})
```

### Example 2: how far is Alpha from the bridge?

```
let bridge = pos(2400, 1800)
let metres = Math.round(unit("ALPHA").distanceTo(bridge))
radio("Alpha, you are " + metres + " metres from the bridge.")
```

## Notes

- The scenario editor shows the map position under the mouse in the bottom right corner:
  use it to find the numbers.
- A size, such as in [unitsInArea()](../functions/unitsInArea.md), is also written with `pos(width, height)`.

## See also

[Position](../objects/Position.md), [unitsInArea()](../functions/unitsInArea.md), [showDialog()](../functions/showDialog.md)
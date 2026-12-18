# unitsInArea()

*Units*

Units of a side in a box (shape "rect", size pos(width, height)) or circle (shape "circle", diameter the larger side).

## How to write it

```syntax
unitsInArea(side, center, size, shape?)
```

**Gives back:** list of [Unit](../objects/Unit.md)

## What it does

Gives back a [List](../objects/List.md) of the units of one side that are inside an area of the map. The area
is a box (the default) or a circle, given by its middle and its size.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| side | text | `"friend"`, `"enemy"`, `"player"` or `"any"` |
| center | [Position](../objects/Position.md) | the middle of the area, e.g. `pos(2000, 1500)` |
| size | [Position](../objects/Position.md) | width and height in metres, e.g. `pos(400, 300)` |
| shape | text, may be left out | `"rect"` (a box, the default) or `"circle"` |

For a circle the larger of width and height is the diameter.

## Examples

### Example 1: enemies near the bridge

```
let near = unitsInArea("enemy", pos(2400, 1800), pos(500, 500), "circle")
if (near.length > 0) {
    radio("Enemy within 250 metres of the bridge!")
}
```

- The circle is 500 m across, so it reaches 250 m from the middle.

### Example 2: around a unit

```
let alpha = unit("ALPHA")
let around = unitsInArea("enemy", alpha.position, pos(1000, 1000), "circle")
alpha.say("I count " + around.length + " enemy units around me.")
```

## Notes

- When the area is a trigger's area, [Trigger.unitsInside()](../methods/Trigger.unitsInside.md) is easier.

## See also

[Trigger.unitsInside()](../methods/Trigger.unitsInside.md), [units()](../functions/units.md), [pos()](../functions/pos.md)
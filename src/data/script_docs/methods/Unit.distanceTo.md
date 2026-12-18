## What it does

Gives back the distance in metres from this unit to another unit or to a map position,
in a straight line.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| unitOrPosition | [[Unit]] or [[Position]] | what to measure to |

## Examples

### Example 1: close to the bridge?

```
// Condition
return unit("ALPHA").distanceTo(pos(2400, 1800)) < 300
```

### Example 2: between two units

```
let gap = unit("ALPHA").distanceTo(unit("BRAVO"))
if (gap > 2000) {
    radio("Alpha and Bravo, you are too far apart. Close up.")
}
```

## See also

[[Position.distanceTo]], [[pos]], [[unitsInArea]]

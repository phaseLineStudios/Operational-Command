# Position.distanceTo()

*[Position](../objects/Position.md) method*

Metres to the other position.

## How to write it

```syntax
position.distanceTo(position)
```

**Gives back:** number

## What it does

Gives back the straight-line distance in metres between two positions.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| position | [Position](../objects/Position.md) | the other point |

## Examples

### Example 1

```
let bridge = pos(2400, 1800)
let town = trigger("town").center
print("The bridge is", Math.round(bridge.distanceTo(town)), "metres from the town")
```

## See also

[Unit.distanceTo()](../methods/Unit.distanceTo.md), [pos()](../functions/pos.md)
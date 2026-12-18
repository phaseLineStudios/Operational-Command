# Math.round()

*[Math](../objects/Math.md) method*

x rounded to the nearest whole number.

## How to write it

```syntax
Math.round(x)
```

**Gives back:** number

## What it does

Gives back `x` rounded to the nearest whole number: `Math.round(4.5)` is `5`, `Math.round(4.4)` is `4`.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| x | number | the number |

## Examples

### Example 1: a clean distance

```
let metres = Math.round(unit("ALPHA").distanceTo(pos(2400, 1800)))
radio("Distance to the bridge: " + metres + " metres.")
```

## See also

[Math.floor()](../methods/Math.floor.md), [Math.ceil()](../methods/Math.ceil.md)
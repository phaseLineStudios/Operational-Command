# Math.floor()

*[Math](../objects/Math.md) method*

The whole number at or below x.

## How to write it

```syntax
Math.floor(x)
```

**Gives back:** number

## What it does

Gives back the whole number at or below `x`: it cuts off what comes after the point. `Math.floor(4.9)` is `4`.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| x | number | the number |

## Examples

### Example 1: whole minutes

```
let minutes = Math.floor(time() / 60)
radio(minutes + " minutes have passed.")
```

## See also

[Math.round()](../methods/Math.round.md), [Math.ceil()](../methods/Math.ceil.md)
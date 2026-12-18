# Math.clamp()

*[Math](../objects/Math.md) method*

x kept between low and high.

## How to write it

```syntax
Math.clamp(x, low, high)
```

**Gives back:** number

## What it does

Gives back `x`, but kept between `low` and `high`: smaller numbers become `low`, larger ones `high`.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| x | number | the number |
| low | number | the smallest allowed |
| high | number | the largest allowed |

## Examples

### Example 1

```
let delay = Math.clamp(units("enemy").length * 60, 120, 600)
setTimer("counterattack", delay)
```

- 60 seconds per enemy unit, but at least 2 and at most 10 minutes.

## See also

[Math.min()](../methods/Math.min.md), [Math.max()](../methods/Math.max.md)
# Unit.gridRef()

*[Unit](../objects/Unit.md) method*

Its grid reference with 6, 8 or 10 digits.

## How to write it

```syntax
unit.gridRef(digits)
```

**Gives back:** text

## What it does

Gives back the unit's grid reference as text, as precise as you ask: 6 digits (to 100 m),
8 digits (to 10 m) or 10 digits (to 1 m). The field `grid` is the 6-digit one.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| digits | number | `6`, `8` or `10` |

## Examples

### Example 1: a precise position report

```
let alpha = unit("ALPHA")
alpha.say("Alpha, position " + alpha.gridRef(8) + ".")
```

## See also

[Unit](../objects/Unit.md), [Unit.distanceTo()](../methods/Unit.distanceTo.md)
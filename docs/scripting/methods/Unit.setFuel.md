# Unit.setFuel()

*[Unit](../objects/Unit.md) method*

Set its fuel, 0 to 100.

## How to write it

```syntax
unit.setFuel(percent)
```

## What it does

Sets how much fuel the unit has, in percent: `0` is empty, `100` full.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| percent | number | from `0` to `100` |

## Examples

### Example 1: start the mission low on fuel

```
// mission script
unit("ALPHA").setFuel(20)
```

### Example 2: a fuel truck arrived (scripted)

```
unit("ALPHA").setFuel(100)
unit("ALPHA").say("Tanks are full, thanks.")
```

## Notes

- The field `fuel` reads the amount, also in percent.

## See also

[onFuelChanged](../events/onFuelChanged.md), [Unit](../objects/Unit.md)
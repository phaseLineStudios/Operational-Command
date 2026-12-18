# Unit.setAmmo()

*[Unit](../objects/Unit.md) method*

Set every kind of ammunition it carries, 0 to 100.

## How to write it

```syntax
unit.setAmmo(percent)
```

## What it does

Sets every kind of ammunition the unit carries, in percent of what it can carry: `0` is
empty, `100` a full load.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| percent | number | from `0` to `100` |

## Examples

### Example 1: start the mission short of ammunition

```
// mission script
unit("ALPHA").setAmmo(30)
```

### Example 2: after an exercise, live rounds must be drawn first

```
let alpha = unit("ALPHA")
alpha.removeMiles()
alpha.setAmmo(0)
```

## Notes

- A supply unit fills it up again when it resupplies.

## See also

[Unit.setFuel()](../methods/Unit.setFuel.md), [onAmmoChanged](../events/onAmmoChanged.md), [Unit](../objects/Unit.md)
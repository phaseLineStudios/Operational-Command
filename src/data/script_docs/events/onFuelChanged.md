## When it happens

When a unit's fuel gets to a new level.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the unit |
| level | text | `"ok"`, `"low"`, `"critical"` or `"empty"` |

## Examples

### Example 1

```
function onFuelChanged(unit, level) {
    if (unit.playable && level == "critical") {
        unit.say("Fuel critical, we can only go a little further.")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[Unit.setFuel]], [[onAmmoChanged]]

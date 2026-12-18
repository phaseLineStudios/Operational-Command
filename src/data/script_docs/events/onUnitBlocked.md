## When it happens

When a unit cannot find a way to the place it was ordered to (a river, a cliff, no road).

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the unit |

## Examples

### Example 1

```
function onUnitBlocked(unit) {
    if (unit.playable) {
        showDialog(unit.callsign + " cannot get there. Engineers may need to build a bridge.")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onUnitArrived]]

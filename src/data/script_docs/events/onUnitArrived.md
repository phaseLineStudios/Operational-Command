## When it happens

When a unit reaches the place it was ordered to move to.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the unit that arrived |

## Examples

### Example 1

```
function onUnitArrived(unit) {
    if (unit.playable) {
        unit.say(unit.callsign + " in position.")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onUnitBlocked]]

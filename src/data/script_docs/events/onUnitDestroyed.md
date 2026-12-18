## When it happens

When a unit is destroyed, on either side.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the unit that was destroyed |

## Examples

### Example 1: report our losses

```
function onUnitDestroyed(unit) {
    if (unit.playable) {
        radio("We lost " + unit.callsign + ".")
    }
}
```

- `unit.playable` is true for the player's own units.

### Example 2: count enemy kills

```
let kills = 0

function onUnitDestroyed(unit) {
    if (unit.side == "enemy") {
        kills++
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onUnitSurrendered]], [[count_losses]], [[fail_if_unit_lost]]

## When it happens

Every time a unit loses men or vehicles.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the unit hit |
| casualties | number | how many it lost this time |
| attacker | [[Unit]] or null | who fired, when known |

## Examples

### Example 1: heavy losses

```
function onUnitDamaged(unit, casualties, attacker) {
    if (unit.playable && casualties >= 3) {
        unit.say("Taking heavy casualties!")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].
- This can happen very often in a battle; keep what it does short.

## See also

[[onUnitDestroyed]], [[onMoraleChanged]]

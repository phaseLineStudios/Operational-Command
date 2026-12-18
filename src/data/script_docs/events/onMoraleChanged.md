## When it happens

When a unit's morale changes.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the unit |
| morale | text | `"steady"`, `"shaken"` or `"broken"` |

## Examples

### Example 1

```
function onMoraleChanged(unit, morale) {
    if (unit.playable && morale == "broken") {
        unit.say("We cannot hold! Falling back!")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[Unit]], [[onUnitDamaged]]

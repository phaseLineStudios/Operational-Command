## When it happens

When the rounds of a fire mission land.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the unit that fired |
| target | [[Position]] | where they landed |

## Examples

### Example 1

```
function onRoundsLanded(unit, target) {
    if (trigger("town").contains(target)) {
        radio("Splash in the town.")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onFireMission]]

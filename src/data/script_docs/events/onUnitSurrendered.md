## When it happens

When a unit surrenders. It is out of the fight, like a destroyed unit.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the unit that surrendered |

## Examples

### Example 1

```
function onUnitSurrendered(unit) {
    if (unit.side == "enemy") {
        radio(unit.title + " has surrendered. Send them to the rear.")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onUnitDestroyed]]

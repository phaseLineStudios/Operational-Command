## What it does

Gives back `true` if the list holds the item.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| item | anything | what to look for |

## Examples

### Example 1: is this one of ours?

```
const ESCORTS = ["ALPHA", "BRAVO"]

function onUnitDestroyed(unit) {
    if (ESCORTS.includes(unit.callsign)) {
        radio("We lost an escort!")
    }
}
```

## Notes

- Units, objectives and triggers are compared as the same thing, not by name.

## See also

[[List.indexOf]], [[Text.includes]]

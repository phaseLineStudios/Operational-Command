# List.includes()

*[List](../objects/List.md) method*

True if the list holds the item.

## How to write it

```syntax
list.includes(item)
```

**Gives back:** true/false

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

[List.indexOf()](../methods/List.indexOf.md), [Text.includes()](../methods/Text.includes.md)
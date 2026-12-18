# List.push()

*[List](../objects/List.md) method*

Add items at the end.

## How to write it

```syntax
list.push(item...)
```

**Gives back:** the new length

## What it does

Adds one or more items at the end of the list and gives back the list's new length.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| item... | anything, one or more | what to add |

## Examples

### Example 1: collect callsigns

```
let lost = []
lost.push("ALPHA")
lost.push("BRAVO", "CHARLIE")
print(lost.length)   // 3
```

### Example 2: remember every lost unit

```
let lost = []

function onUnitDestroyed(unit) {
    lost.push(unit.callsign)
    radio("Lost so far: " + lost.join(", "))
}
```

- `lost` lives at the top of the mission script, so it keeps growing between calls.

## See also

[List.pop()](../methods/List.pop.md), [List.unshift()](../methods/List.unshift.md), [List](../objects/List.md)
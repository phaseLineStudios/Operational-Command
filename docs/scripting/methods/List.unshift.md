# List.unshift()

*[List](../objects/List.md) method*

Add an item at the start.

## How to write it

```syntax
list.unshift(item)
```

**Gives back:** the new length

## What it does

Adds an item at the start of the list and gives back the new length.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| item | anything | what to add at the front |

## Examples

### Example 1: most urgent first

```
let tasks = ["resupply"]
tasks.unshift("evacuate wounded")   // now ["evacuate wounded", "resupply"]
```

## See also

[List.push()](../methods/List.push.md), [List.shift()](../methods/List.shift.md)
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

[[List.push]], [[List.shift]]

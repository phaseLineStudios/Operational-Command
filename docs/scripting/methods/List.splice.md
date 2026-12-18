# List.splice()

*[List](../objects/List.md) method*

Take count items (all to the end) out from start.

## How to write it

```syntax
list.splice(start, count?)
```

**Gives back:** list

## What it does

Takes items out of the list itself, from `start`, and gives back the items taken out.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| start | number | where to start (0 is the first item) |
| count | number, may be left out | how many to take out; all to the end if left out |

## Examples

### Example 1: remove one item

```
let column = ["ALPHA", "BRAVO", "CHARLIE"]
let place = column.indexOf("BRAVO")
if (place >= 0) {
    column.splice(place, 1)   // column is now ["ALPHA", "CHARLIE"]
}
```

## See also

[List.slice()](../methods/List.slice.md), [List.indexOf()](../methods/List.indexOf.md)
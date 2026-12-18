# List.slice()

*[List](../objects/List.md) method*

A copy of the items from start up to (not with) end.

## How to write it

```syntax
list.slice(start, end?)
```

**Gives back:** list

## What it does

Gives back a copy of part of the list: the items from `start` up to, but not including, `end`. The list itself stays as it was. Negative numbers count from the end.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| start | number | where to start (0 is the first item) |
| end | number, may be left out | where to stop; the end of the list if left out |

## Examples

### Example 1: the first two

```
let all = ["ALPHA", "BRAVO", "CHARLIE", "DELTA"]
let lead = all.slice(0, 2)   // ["ALPHA", "BRAVO"]
let rest = all.slice(2)      // ["CHARLIE", "DELTA"]
```

## See also

[List.splice()](../methods/List.splice.md), [Text.slice()](../methods/Text.slice.md)
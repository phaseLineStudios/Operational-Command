# List.pop()

*[List](../objects/List.md) method*

Take the last item off.

## How to write it

```syntax
list.pop()
```

**Gives back:** the item, or null

## What it does

Takes the last item off the list and gives it back. On an empty list it gives back `null`.

## Examples

### Example 1: take the last one

```
let order = ["ALPHA", "BRAVO", "CHARLIE"]
let last = order.pop()   // "CHARLIE"; the list is now ["ALPHA", "BRAVO"]
```

## See also

[List.push()](../methods/List.push.md), [List.shift()](../methods/List.shift.md)
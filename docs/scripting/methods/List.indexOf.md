# List.indexOf()

*[List](../objects/List.md) method*

Where the item is, -1 if it is not there.

## How to write it

```syntax
list.indexOf(item)
```

**Gives back:** number

## What it does

Gives back where the item is in the list (counting from 0), or `-1` if it is not there.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| item | anything | what to look for |

## Examples

### Example 1: position in the column

```
let column = ["ALPHA", "BRAVO", "CHARLIE"]
let place = column.indexOf("BRAVO")   // 1
if (place >= 0) {
    radio("Bravo is vehicle number " + (place + 1) + " in the column.")
}
```

## See also

[List.includes()](../methods/List.includes.md)
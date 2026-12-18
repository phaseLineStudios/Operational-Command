# List.join()

*[List](../objects/List.md) method*

The items as one text, "," between them by default.

## How to write it

```syntax
list.join(separator?)
```

**Gives back:** text

## What it does

Gives back all items joined into one text, with a separator between them (`","` if you give none).

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| separator | text, may be left out | what goes between the items, e.g. `", "` |

## Examples

### Example 1: a list in a message

```
let names = []
for (let u of units("player")) {
    names.push(u.callsign)
}
radio("Units in the fight: " + names.join(", "))
```

## See also

[Text.split()](../methods/Text.split.md)
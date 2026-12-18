# List.concat()

*[List](../objects/List.md) method*

A new list: this one, then the other.

## How to write it

```syntax
list.concat(list)
```

**Gives back:** list

## What it does

Gives back a new list: this list's items followed by the other list's. Neither list changes.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| list | [List](../objects/List.md) | the list to add after this one |

## Examples

### Example 1: everyone on our side

```
let ours = units("player").concat(units("friend"))
```

## See also

[List.push()](../methods/List.push.md)
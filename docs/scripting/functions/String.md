# String()

*Language*

The value as text.

## How to write it

```syntax
String(value)
```

**Gives back:** text

## What it does

Gives back a value as text. Numbers lose a `.0` at the end (`12.0` becomes `"12"`).

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| value | anything | the value to turn into text |

## Examples

### Example 1

```
let label = "Grid " + String(452) + "-" + String(318)
```

## Notes

- Joining with `+` already turns numbers into text (`"Grid " + 452`), so `String` is rarely
  needed.

## See also

[Number()](../functions/Number.md), [Text](../objects/Text.md)
## What it does

Gives back the smallest of the numbers.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| x... | numbers, one or more | the numbers to compare |

## Examples

### Example 1: never above 100

```
let fuel = Math.min(unit("ALPHA").fuel + 30, 100)
unit("ALPHA").setFuel(fuel)
```

## See also

[[Math.max]], [[Math.clamp]]

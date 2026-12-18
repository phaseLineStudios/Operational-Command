# Math.max()

*[Math](../objects/Math.md) method*

The largest of the numbers.

## How to write it

```syntax
Math.max(x...)
```

**Gives back:** number

## What it does

Gives back the largest of the numbers.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| x... | numbers, one or more | the numbers to compare |

## Examples

### Example 1: the strongest unit's strength

```
let best = 0
for (let u of units("player")) {
    best = Math.max(best, u.strength)
}
```

## See also

[Math.min()](../methods/Math.min.md)
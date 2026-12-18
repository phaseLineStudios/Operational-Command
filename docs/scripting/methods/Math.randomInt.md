# Math.randomInt()

*[Math](../objects/Math.md) method*

A random whole number from low to high (both may come).

## How to write it

```syntax
Math.randomInt(low, high)
```

**Gives back:** number

## What it does

Gives back a random whole number from `low` to `high`; both can come up.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| low | number | the smallest it may be |
| high | number | the largest it may be |

## Examples

### Example 1: an attack at an unknown time

```
setTimer("attack", Math.randomInt(10, 20) * 60)
```

- Sometime between minute 10 and minute 20.

### Example 2: pick a random enemy unit

```
let enemies = units("enemy")
if (enemies.length > 0) {
    let pick = enemies[Math.randomInt(0, enemies.length - 1)]
    print(pick.callsign)
}
```

## See also

[Math.random()](../methods/Math.random.md)
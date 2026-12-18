# Math.random()

*[Math](../objects/Math.md) method*

A random number from 0 up to 1.

## How to write it

```syntax
Math.random()
```

**Gives back:** number

## What it does

Gives back a random number from 0 up to (not including) 1, like `0.4271`. Use it for chances.

## Examples

### Example 1: a 30% chance

```
if (Math.random() < 0.3) {
    trigger("ambush").activate()
}
```

- `Math.random()` is below 0.3 three times in ten, on average.

## Notes

- The random numbers come from the mission's own dice: the same mission replays the same way.

## See also

[Math.randomInt()](../methods/Math.randomInt.md)
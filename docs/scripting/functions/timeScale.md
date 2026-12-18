# timeScale()

*Mission*

How fast the clock runs (1 is real time).

## How to write it

```syntax
timeScale()
```

**Gives back:** number

## What it does

Gives back how fast the mission clock runs: `1` is real time, `2` twice as fast, and so on.

## Examples

### Example 1: a hint about speed

```
if (timeScale() > 4) {
    showDialog("Careful: at high speed things happen fast. Slow down when in contact.")
}
```

## Notes

- Most scripts never need this: [time()](../functions/time.md), [sleep()](../functions/sleep.md) and timers already follow the clock's
  speed by themselves.

## See also

[time()](../functions/time.md), [isRunning()](../functions/isRunning.md)
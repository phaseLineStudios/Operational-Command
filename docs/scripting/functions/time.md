# time()

*Mission*

Mission seconds since the start.

## How to write it

```syntax
time()
```

**Gives back:** number

## What it does

Gives back how many seconds of **mission time** have passed since the mission started. Mission
time is the game's own clock: it stands still while the game is paused and runs faster when
the player speeds the game up. Before the mission starts it is `0`.

This is the function to use for anything *"after so many minutes"*.

## Examples

### Example 1: fire a trigger after ten minutes

Put this in a trigger's **Condition** box:

```
return time() > 600
```

- `time()` gives the seconds passed, say `612.4`.
- `> 600` asks *is that more than 600?* (600 seconds is 10 minutes).
- `return` gives the answer to the trigger. Once it is `true`, the trigger fires.

### Example 2: tell the player how long it took

```
let minutes = Math.floor(time() / 60)
radio("You took the bridge in " + minutes + " minutes.")
```

- `time() / 60` turns seconds into minutes, e.g. `12.7`.
- [Math.floor()](../methods/Math.floor.md) cuts off the part after the point: `12`.
- The message joins the text and the number: *"You took the bridge in 12 minutes."*

### Example 3: a time window

```
// fire only between minute 5 and minute 15
return time() >= 5 * 60 && time() <= 15 * 60
```

## Notes

- Minutes are easier to read as `10 * 60` than as `600`.
- The time is a number with decimals; compare with `>` or `<`, not with `==`, since it is
  almost never exactly `600`.

## Common mistakes

```wrong
return time() == 600   // almost never exactly 600: use > 600
```

## See also

[sleep()](../functions/sleep.md), [setTimer()](../functions/setTimer.md), [isRunning()](../functions/isRunning.md), [timeScale()](../functions/timeScale.md)
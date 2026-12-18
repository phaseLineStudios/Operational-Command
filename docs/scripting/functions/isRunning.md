# isRunning()

*Mission*

True while the mission clock runs.

## How to write it

```syntax
isRunning()
```

**Gives back:** true/false

## What it does

Gives back `true` while the mission clock is running, and `false` before the start, while the
player has paused the game, and after the mission ended.

## Examples

### Example 1: only while the battle is on

```
// Condition: fire when a player unit is inside, but not while paused
return isRunning()
```

### Example 2: remind the player to start

```
// mission script
sleepReal(30)
if (!isRunning()) {
    showDialog("Press the clock on the table to start the mission.", {pointAt: "%Clock"})
}
```

- [sleepReal()](../functions/sleepReal.md) waits 30 real seconds (mission time does not pass before the start).
- `!isRunning()` means *the clock is not running*.

## See also

[missionState()](../functions/missionState.md), [time()](../functions/time.md), [timeScale()](../functions/timeScale.md)
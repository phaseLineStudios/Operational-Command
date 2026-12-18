# clearTimer()

*Waits and timers*

Stop the timer.

## How to write it

```syntax
clearTimer(name)
```

## What it does

Stops a timer set with [setTimer()](../functions/setTimer.md), so it does not go off (any more).

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| name | text | the timer's name |

## Examples

### Example 1: cancel the counterattack

```
// When it fires (the enemy's staging area was taken first)
clearTimer("counterattack")
radio("The enemy will not be counterattacking now.")
```

## Notes

- Stopping a timer that is not running does nothing.

## See also

[setTimer()](../functions/setTimer.md), [onTimer](../events/onTimer.md)
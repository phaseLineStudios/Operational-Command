# setTimer()

*Waits and timers*

Call onTimer(name) in the mission script after this many mission seconds (again and again with repeat true).

## How to write it

```syntax
setTimer(name, seconds, repeat?)
```

## What it does

Sets a timer with a name. When the time is up, the game calls [onTimer](../events/onTimer.md) in the mission
script with that name. The script that set the timer does not wait: it goes on at once.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| name | text | a name you choose, to know which timer went off |
| seconds | number | mission seconds until it goes off |
| repeat | true/false, may be left out | `true`: go off again every time that many seconds pass |

## Examples

### Example 1: something in five minutes

```
// mission script
setTimer("air_support", 300)

function onTimer(name) {
    if (name == "air_support") {
        radio("Air support is now available.")
    }
}
```

### Example 2: a report every two minutes

```
// mission script
setTimer("sitrep", 120, true)

function onTimer(name) {
    if (name == "sitrep") {
        radio("HQ: " + units("enemy").length + " enemy units still active.")
    }
}
```

### Example 3: start a timer from a trigger

```
// When it fires: the enemy counterattacks ten minutes after the bridge falls
setTimer("counterattack", 600)
```

## Notes

- Setting a timer with a name already in use starts that timer again from now.
- Timers count mission time, like [sleep()](../functions/sleep.md).
- Stop a timer with [clearTimer()](../functions/clearTimer.md).

## See also

[onTimer](../events/onTimer.md), [clearTimer()](../functions/clearTimer.md), [sleep()](../functions/sleep.md), [Waiting and timing](../lessons/10_waiting.md)
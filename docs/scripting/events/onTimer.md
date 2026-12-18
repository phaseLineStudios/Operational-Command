# onTimer

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A timer set with setTimer went off.

## How to write it

```syntax
function onTimer(name) {
    // what to do
}
```

## When it happens

When a timer set with [setTimer()](../functions/setTimer.md) goes off.

## What you get

| Value | Kind | What it is |
|---|---|---|
| name | text | the timer's name, as given to setTimer |

## Examples

### Example 1: several timers, one handler

```
setTimer("artillery", 120)
setTimer("reinforcements", 600)

function onTimer(name) {
    if (name == "artillery") {
        radio("Enemy artillery is registering on the ridge.")
    } else if (name == "reinforcements") {
        radio("Reinforcements have arrived at the rear.")
    }
}
```

- One `onTimer` handles every timer; the name tells them apart.

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[setTimer()](../functions/setTimer.md), [clearTimer()](../functions/clearTimer.md)
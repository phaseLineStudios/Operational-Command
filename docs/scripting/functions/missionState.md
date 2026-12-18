# missionState()

*Mission*

Where the mission is: "init" (before the clock first runs), "running", "paused" or "completed".

## How to write it

```syntax
missionState()
```

**Gives back:** text

## What it does

Gives back, as text, where the mission is:

| Text | Means |
|---|---|
| `"init"` | loaded, but the clock has not run yet |
| `"running"` | the clock is running |
| `"paused"` | the player paused the game |
| `"completed"` | the mission has ended |

## Examples

### Example 1: something only before the start

```
if (missionState() == "init") {
    showDialog("Study the briefing before you start the clock.")
}
```

## Notes

- To just ask *is the clock running?*, [isRunning()](../functions/isRunning.md) is shorter.

## See also

[isRunning()](../functions/isRunning.md), [onMissionStart](../events/onMissionStart.md), [onMissionEnd](../events/onMissionEnd.md)
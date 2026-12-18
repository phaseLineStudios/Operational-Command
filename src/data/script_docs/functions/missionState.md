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

- To just ask *is the clock running?*, [[isRunning]] is shorter.

## See also

[[isRunning]], [[onMissionStart]], [[onMissionEnd]]

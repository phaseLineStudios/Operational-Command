# onMissionStart

*Event, written in the [mission script](../lessons/06_mission_script.md)*

The mission clock runs for the first time.

## How to write it

```syntax
function onMissionStart() {
    // what to do
}
```

## When it happens

Once, when the mission clock runs for the first time (the player starts the mission). Lines at the top level of the mission script run earlier, when the mission loads.

## Examples

### Example 1: a welcome message

```
function onMissionStart() {
    radio("All units, this is HQ. Operation is go. Good luck.")
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).
- A good place for messages that should come when the battle begins, not while the player reads the briefing.

## See also

[onMissionEnd](../events/onMissionEnd.md), [missionState()](../functions/missionState.md)
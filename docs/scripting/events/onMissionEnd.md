# onMissionEnd

*Event, written in the [mission script](../lessons/06_mission_script.md)*

The mission ends (it cannot wait any more).

## How to write it

```syntax
function onMissionEnd() {
    // what to do
}
```

## When it happens

Once, when the mission ends: because every objective was decided, or [endMission()](../functions/endMission.md) was called. Waiting ([sleep()](../functions/sleep.md)) does not work here any more: the mission is over.

## Examples

### Example 1: a last log line

```
function onMissionEnd() {
    print("mission ended after", time(), "seconds")
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onMissionStart](../events/onMissionStart.md), [endMission()](../functions/endMission.md)
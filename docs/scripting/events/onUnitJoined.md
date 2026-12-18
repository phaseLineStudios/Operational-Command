# onUnitJoined

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A held-back unit joined the mission.

## How to write it

```syntax
function onUnitJoined(unit) {
    // what to do
}
```

## When it happens

When a unit that was held back joins the mission. In the scenario editor, Ctrl+drag from a
trigger to a placed unit or a deployment slot to hold that unit back: it is not on the map,
cannot be ordered and is not seen until the trigger activates. Then it appears where it was
placed.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit that joined |

## Examples

### Example 1

```
function onUnitJoined(unit) {
    if (unit.side == "friend") {
        radio(unit.callsign + " has joined you. It is yours to command.")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).
- A held-back unit that never joins stays out of the mission and out of the debrief.

## See also

[onTriggerActivated](../events/onTriggerActivated.md), [onUnitArrived](../events/onUnitArrived.md)
# onUnitArrived

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A unit reached where it was sent.

## How to write it

```syntax
function onUnitArrived(unit) {
    // what to do
}
```

## When it happens

When a unit reaches the place it was ordered to move to.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit that arrived |

## Examples

### Example 1

```
function onUnitArrived(unit) {
    if (unit.playable) {
        unit.say(unit.callsign + " in position.")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onUnitBlocked](../events/onUnitBlocked.md)
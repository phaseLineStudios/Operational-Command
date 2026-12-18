# onUnitBlocked

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A unit could not find a way to where it was sent.

## How to write it

```syntax
function onUnitBlocked(unit) {
    // what to do
}
```

## When it happens

When a unit cannot find a way to the place it was ordered to (a river, a cliff, no road).

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit |

## Examples

### Example 1

```
function onUnitBlocked(unit) {
    if (unit.playable) {
        showDialog(unit.callsign + " cannot get there. Engineers may need to build a bridge.")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onUnitArrived](../events/onUnitArrived.md)
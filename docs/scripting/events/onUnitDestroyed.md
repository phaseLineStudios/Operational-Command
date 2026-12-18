# onUnitDestroyed

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A unit was destroyed.

## How to write it

```syntax
function onUnitDestroyed(unit) {
    // what to do
}
```

## When it happens

When a unit is destroyed, on either side.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit that was destroyed |

## Examples

### Example 1: report our losses

```
function onUnitDestroyed(unit) {
    if (unit.playable) {
        radio("We lost " + unit.callsign + ".")
    }
}
```

- `unit.playable` is true for the player's own units.

### Example 2: count enemy kills

```
let kills = 0

function onUnitDestroyed(unit) {
    if (unit.side == "enemy") {
        kills++
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onUnitSurrendered](../events/onUnitSurrendered.md), [Fail after too many losses](../recipes/count_losses.md), [Fail an objective when a unit is lost](../recipes/fail_if_unit_lost.md)
# onUnitDamaged

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A unit lost soldiers or vehicles; attacker may be null.

## How to write it

```syntax
function onUnitDamaged(unit, casualties, attacker) {
    // what to do
}
```

## When it happens

Every time a unit loses men or vehicles.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit hit |
| casualties | number | how many it lost this time |
| attacker | [Unit](../objects/Unit.md) or null | who fired, when known |

## Examples

### Example 1: heavy losses

```
function onUnitDamaged(unit, casualties, attacker) {
    if (unit.playable && casualties >= 3) {
        unit.say("Taking heavy casualties!")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).
- This can happen very often in a battle; keep what it does short.

## See also

[onUnitDestroyed](../events/onUnitDestroyed.md), [onMoraleChanged](../events/onMoraleChanged.md)
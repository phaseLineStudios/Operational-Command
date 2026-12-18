# onMilesKill

*Event, written in the [mission script](../lessons/06_mission_script.md)*

MILES hits put a unit out of the exercise; shooter fired the last hit.

## How to write it

```syntax
function onMilesKill(unit, shooter) {
    // what to do
}
```

## When it happens

When MILES hits put a unit out of the exercise. MILES is the laser training gear of the 1980s:
units with MILES (set in the scenario editor) fire blanks, and a hit from one only counts
against another unit with MILES. A unit hit hard enough stops and is out until an umpire
resets it ([Unit.resetMiles()](../methods/Unit.resetMiles.md)). Nobody is really hurt.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit put out of the exercise |
| shooter | [Unit](../objects/Unit.md) | the unit that fired the last hit |

## Examples

### Example 1: the umpire calls it

```
function onMilesKill(unit, shooter) {
    radio("Umpire: " + unit.callsign + ", you are dead. " + shooter.callsign + " got you.")
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).
- The unit's field `milesOut` is true until it is reset.

## See also

[Unit.resetMiles()](../methods/Unit.resetMiles.md), [Unit.removeMiles()](../methods/Unit.removeMiles.md), [onUnitDestroyed](../events/onUnitDestroyed.md)
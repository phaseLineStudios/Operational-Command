## When it happens

When MILES hits put a unit out of the exercise. MILES is the laser training gear of the 1980s:
units with MILES (set in the scenario editor) fire blanks, and a hit from one only counts
against another unit with MILES. A unit hit hard enough stops and is out until an umpire
resets it ([[Unit.resetMiles]]). Nobody is really hurt.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the unit put out of the exercise |
| shooter | [[Unit]] | the unit that fired the last hit |

## Examples

### Example 1: the umpire calls it

```
function onMilesKill(unit, shooter) {
    radio("Umpire: " + unit.callsign + ", you are dead. " + shooter.callsign + " got you.")
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].
- The unit's field `milesOut` is true until it is reset.

## See also

[[Unit.resetMiles]], [[Unit.removeMiles]], [[onUnitDestroyed]]

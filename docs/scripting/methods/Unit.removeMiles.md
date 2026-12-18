# Unit.removeMiles()

*[Unit](../objects/Unit.md) method*

Take off its MILES gear: from now on it fires live rounds.

## How to write it

```syntax
unit.removeMiles()
```

## What it does

Takes off the unit's MILES exercise gear. From now on it fires live rounds, which spend its
ammunition and hurt whoever they hit, and MILES hits no longer count against it.

## Examples

### Example 1: the exercise ends for real

```
for (let u of units()) {
    if (u.playable && u.miles) {
        u.removeMiles()
        u.setAmmo(0)  // live rounds are drawn from the ammunition point
    }
}
radio("All stations, this is no drill. Draw live ammunition.")
```

## Notes

- Set MILES on a unit or deployment slot in the scenario editor ("MILES (exercise)").
- A unit with MILES fires blanks: they cost no ammunition and hurt nobody. Its hits only
  count against other units with MILES.

## See also

[Unit.resetMiles()](../methods/Unit.resetMiles.md), [Unit.setAmmo()](../methods/Unit.setAmmo.md), [onMilesKill](../events/onMilesKill.md), [Unit](../objects/Unit.md)
# Unit.resetMiles()

*[Unit](../objects/Unit.md) method*

The umpire puts it back in the exercise: its MILES hits are cleared.

## How to write it

```syntax
unit.resetMiles()
```

## What it does

The umpire puts the unit back in the exercise: the MILES hits it took are cleared and it can
move and fire again. Only units with MILES gear take MILES hits (field `miles`).

## Examples

### Example 1: the umpire resets a unit a minute after it is put out

```
function onMilesKill(unit, shooter) {
    radio("Umpire: " + unit.callsign + " is out. Back in the lane in one minute.")
    sleep(60)
    unit.resetMiles()
    radio("Umpire: " + unit.callsign + " is back in the exercise.")
}
```

## Notes

- MILES hits never hurt anyone: the unit's real strength and equipment stay as they were.

## See also

[onMilesKill](../events/onMilesKill.md), [Unit.removeMiles()](../methods/Unit.removeMiles.md), [Unit](../objects/Unit.md)
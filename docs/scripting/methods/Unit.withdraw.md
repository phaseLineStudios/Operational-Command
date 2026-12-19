# Unit.withdraw()

*[Unit](../objects/Unit.md) method*

Take it off the map: it leaves the mission (an exercise enemy sent home).

## How to write it

```syntax
unit.withdraw()
```

**Gives back:** true/false

## What it does

Takes the unit off the map: it leaves the mission where it stands. Nobody sees it, shoots at it
or supplies it any more, and it gives no orders or reports. Gives back true if it was in the
mission.

After that, `unit()` no longer finds it by its callsign.

## Examples

### Example 1: send the exercise enemy home

```
radio("Sabre 6, Umpire. ROT is out of the lane for the rest of the day. Out.", {from: "UMPIRE"})
if (unit("ROT")) {
    unit("ROT").withdraw()
}
```

## See also

[Unit.resetMiles()](../methods/Unit.resetMiles.md), [onUnitJoined](../events/onUnitJoined.md), [Unit](../objects/Unit.md)
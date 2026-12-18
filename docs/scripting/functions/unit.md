# unit()

*Units*

The unit with this callsign or id.

## How to write it

```syntax
unit(callsignOrId)
```

**Gives back:** [Unit](../objects/Unit.md) or null

## What it does

Finds one unit by its **callsign** (like `"ALPHA"`) or its id in the scenario, and gives it
back as a [Unit](../objects/Unit.md). Through it you can read the unit's strength, position and morale, make it
speak, and more.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| callsignOrId | text | the unit's callsign (capitals or not) or its scenario id |

## Examples

### Example 1: read a fact

```
print(unit("ALPHA").strength)
```

- `unit("ALPHA")` finds the unit with the callsign ALPHA.
- `.strength` is how many men or vehicles it has left.

### Example 2: make it speak

```
unit("BRAVO").say("Bravo, in position at the treeline.")
```

### Example 3: check it exists first

```
let scout = unit("SCOUT")
if (scout != null && !scout.isDestroyed) {
    scout.say("Scout here. I see movement on the ridge.")
}
```

- `scout != null` asks *was a unit found at all?*
- `!scout.isDestroyed` asks *is it still in the fight?*

## Notes

- Gives back `null` when there is no such unit, for example when the player did not take
  that unit into the mission.
- A destroyed unit is still found; check its `isDestroyed` field.
- Player units get their callsigns when the player deploys them; the scenario's own units
  have the callsigns set in the editor.

## Common mistakes

```wrong
unit(ALPHA)   // the callsign is text: unit("ALPHA")
```

## See also

[Unit](../objects/Unit.md), [units()](../functions/units.md), [unitsInArea()](../functions/unitsInArea.md), [findUnitByRole()](../functions/findUnitByRole.md)
# onFuelChanged

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A unit's fuel is now "ok", "low", "critical" or "empty".

## How to write it

```syntax
function onFuelChanged(unit, level) {
    // what to do
}
```

## When it happens

When a unit's fuel gets to a new level.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit |
| level | text | `"ok"`, `"low"`, `"critical"` or `"empty"` |

## Examples

### Example 1

```
function onFuelChanged(unit, level) {
    if (unit.playable && level == "critical") {
        unit.say("Fuel critical, we can only go a little further.")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[Unit.setFuel()](../methods/Unit.setFuel.md), [onAmmoChanged](../events/onAmmoChanged.md)
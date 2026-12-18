# onAmmoChanged

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A unit's ammunition (e.g. "TANK_GUN") is now "ok", "low", "critical" or "empty".

## How to write it

```syntax
function onAmmoChanged(unit, ammo, level) {
    // what to do
}
```

## When it happens

When one of a unit's ammunition types gets to a new level.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit |
| ammo | text | the kind, e.g. `"SMALL_ARMS"`, `"TANK_GUN"`, `"AT_ROCKET"` |
| level | text | `"ok"`, `"low"`, `"critical"` or `"empty"` |

## Examples

### Example 1

```
function onAmmoChanged(unit, ammo, level) {
    if (unit.playable && level == "empty") {
        unit.say("We are out of " + ammo.toLowerCase() + " ammunition!")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[Warn when a unit runs low on ammunition](../recipes/low_ammo_warning.md), [onFuelChanged](../events/onFuelChanged.md)
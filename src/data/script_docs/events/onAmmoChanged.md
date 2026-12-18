## When it happens

When one of a unit's ammunition types gets to a new level.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the unit |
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

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[low_ammo_warning]], [[onFuelChanged]]

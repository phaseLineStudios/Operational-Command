# Warn when a unit runs low on ammunition

A player unit calls for resupply when one of its ammunition types is nearly gone.

## In the mission script

```
function onAmmoChanged(unit, ammo, level) {
    if (unit.playable && level == "critical") {
        unit.say(unit.callsign + ", we are almost out of ammunition. Request resupply.")
    }
}
```

## Fuel too

```
function onFuelChanged(unit, level) {
    if (unit.playable && level == "low") {
        unit.say("Fuel is getting low.")
    }
}
```

**Uses:** [onAmmoChanged](../events/onAmmoChanged.md), [onFuelChanged](../events/onFuelChanged.md), [Unit.say()](../methods/Unit.say.md).
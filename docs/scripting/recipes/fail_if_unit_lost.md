# Fail an objective when a unit is lost

The convoy must survive. If the unit with the callsign CONVOY is destroyed or surrenders, the
objective fails.

## In the mission script

```
function onUnitDestroyed(unit) {
    if (unit.callsign == "CONVOY") {
        objective("protect_convoy").fail()
        radio("We lost the convoy. Mission failed.")
    }
}

function onUnitSurrendered(unit) {
    if (unit.callsign == "CONVOY") {
        objective("protect_convoy").fail()
    }
}
```

## Several units

To watch several units, keep their callsigns in a list and use
[List.includes()](../methods/List.includes.md):

```
const VIP = ["CONVOY", "MEDIC"]

function onUnitDestroyed(unit) {
    if (VIP.includes(unit.callsign)) {
        objective("protect_convoy").fail()
    }
}
```

**Uses:** [onUnitDestroyed](../events/onUnitDestroyed.md), [onUnitSurrendered](../events/onUnitSurrendered.md), [Objective.fail()](../methods/Objective.fail.md).
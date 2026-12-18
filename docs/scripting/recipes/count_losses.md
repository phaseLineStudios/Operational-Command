# Fail after too many losses

Count how many of the player's units are lost; after three, the mission fails.

## In the mission script

```
const MAX_LOSSES = 3
let losses = 0

function onUnitDestroyed(unit) {
    if (!unit.playable) {
        return          // only the player's own units count
    }
    losses++
    radio("We lost " + unit.callsign + ". That is " + losses + " of " + MAX_LOSSES + ".")
    if (losses >= MAX_LOSSES) {
        objective("hold_town").fail()
        endMission()
    }
}
```

## How it works

- `losses` is made at the top of the mission script, so it keeps its value between calls.
- `return` inside the handler leaves it early for units that are not the player's.

**Uses:** [onUnitDestroyed](../events/onUnitDestroyed.md), [Objective.fail()](../methods/Objective.fail.md), [endMission()](../functions/endMission.md).
# Reacting to the game: events

Things happen in a battle: units are destroyed, objectives are taken, the player calls on
the radio. Your script can react to each of them with an **event handler**: a function in
the mission script whose name is the event's name.

```
// mission script
function onUnitDestroyed(unit) {
    if (unit.side == "friend") {
        radio("We lost " + unit.callsign + ".")
    }
}
```

The game calls `onUnitDestroyed` every time a unit is destroyed, and gives it that unit. You
never call it yourself.

## The rules

- Handlers go in the **mission script**, at the top level.
- The name must be exactly the event's name, `onUnitDestroyed` and not `onunitdestroyed`. The
  editor tells you if there is no event with that name.
- The values in brackets are what the event tells you. You may name them as you like, but
  they come in the order the event's page lists.
- A handler may [[sleep]] and wait like any script.

## Keeping count

Variables at the top of the mission script remember things between calls:

```
let losses = 0

function onUnitDestroyed(unit) {
    if (unit.playable) {
        losses++
        if (losses == 3) {
            objective("hold_town").fail()
        }
    }
}
```

## Some useful events

| Event | Happens when |
|---|---|
| [[onMissionStart]] | the clock runs for the first time |
| [[onTimer]] | a timer you set goes off |
| [[onUnitDestroyed]] | a unit is destroyed |
| [[onContactGained]] | a unit spots an enemy |
| [[onObjectiveCompleted]] | an objective is completed |
| [[onRadio]] | the player says something on the radio |

All events are listed under **Events** on the left.

**Next:** [[mistakes]].

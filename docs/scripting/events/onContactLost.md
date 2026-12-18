# onContactLost

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A unit lost sight of an enemy.

## How to write it

```syntax
function onContactLost(observer, target) {
    // what to do
}
```

## When it happens

When a unit loses sight of an enemy it saw.

## What you get

| Value | Kind | What it is |
|---|---|---|
| observer | [Unit](../objects/Unit.md) | the unit that saw it |
| target | [Unit](../objects/Unit.md) | the enemy now out of sight |

## Examples

### Example 1

```
function onContactLost(observer, target) {
    if (observer.callsign == "SCOUT") {
        observer.say("Lost sight of the enemy " + target.title + ".")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onContactGained](../events/onContactGained.md)
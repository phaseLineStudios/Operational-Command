# onContactGained

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A unit spotted an enemy.

## How to write it

```syntax
function onContactGained(observer, target) {
    // what to do
}
```

## When it happens

When a unit spots an enemy unit it did not see before.

## What you get

| Value | Kind | What it is |
|---|---|---|
| observer | [Unit](../objects/Unit.md) | the unit that sees |
| target | [Unit](../objects/Unit.md) | the enemy it sees |

## Examples

### Example 1: first contact

```
let reported = false

function onContactGained(observer, target) {
    if (!reported && observer.playable) {
        reported = true
        observer.say("Contact! " + target.title + " at " + target.grid + ".")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).
- Happens often; use a variable to react only once.

## See also

[onContactLost](../events/onContactLost.md), [Report the first enemy contact](../recipes/first_contact.md)
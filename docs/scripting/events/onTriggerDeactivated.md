# onTriggerDeactivated

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A trigger deactivated.

## How to write it

```syntax
function onTriggerDeactivated(trigger) {
    // what to do
}
```

## When it happens

When an active trigger's area test or condition stops holding (its **When it stops** box runs too).

## What you get

| Value | Kind | What it is |
|---|---|---|
| trigger | [Trigger](../objects/Trigger.md) | the trigger |

## Examples

### Example 1

```
function onTriggerDeactivated(trigger) {
    if (trigger.id == "town") {
        radio("We have been pushed out of the town!")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onTriggerActivated](../events/onTriggerActivated.md)
# onTriggerActivated

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A trigger activated.

## How to write it

```syntax
function onTriggerActivated(trigger) {
    // what to do
}
```

## When it happens

When any trigger fires, right after its **When it fires** box started.

## What you get

| Value | Kind | What it is |
|---|---|---|
| trigger | [Trigger](../objects/Trigger.md) | the trigger that fired |

## Examples

### Example 1

```
function onTriggerActivated(trigger) {
    print("trigger fired:", trigger.id, "at", time())
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).
- Usually you put the reaction in the trigger's own box instead; this is handy to log or count triggers in one place.

## See also

[onTriggerDeactivated](../events/onTriggerDeactivated.md), [Trigger](../objects/Trigger.md)
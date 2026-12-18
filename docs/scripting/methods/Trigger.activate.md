# Trigger.activate()

*[Trigger](../objects/Trigger.md) method*

Activate it now, whatever its condition (once, if it runs once).

## How to write it

```syntax
trigger.activate()
```

**Gives back:** true/false

## What it does

Fires the trigger now, whatever its area test and condition say. Its **When it fires** box
runs. Gives back `true` if it fired, `false` if it is already active or was set to fire only
once and already has.

## Examples

### Example 1: one trigger fires another

```
// When it fires (of a trigger at the edge of the village)
trigger("ambush").activate()
```

### Example 2: from an event

```
function onContactGained(observer, target) {
    if (observer.callsign == "VICTOR") {
        trigger("ambush").activate()
    }
}
```

## See also

[Trigger](../objects/Trigger.md), [onTriggerActivated](../events/onTriggerActivated.md)
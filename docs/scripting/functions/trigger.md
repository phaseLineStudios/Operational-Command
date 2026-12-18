# trigger()

*Mission*

The trigger with this id.

## How to write it

```syntax
trigger(id)
```

**Gives back:** [Trigger](../objects/Trigger.md) or null

## What it does

Finds a trigger by its **id** and gives it back as a [Trigger](../objects/Trigger.md). With it you can ask what is
inside its area, or fire it from another script.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| id | text | the trigger's id, as set in its settings |

## Examples

### Example 1: count enemies in another trigger's area

```
// Condition of the trigger "ambush": fire when 2 or more enemies are in "town"
return trigger("town").countInside("enemy") >= 2
```

### Example 2: fire another trigger

```
trigger("ambush").activate()
```

- [Trigger.activate()](../methods/Trigger.activate.md) fires the trigger at once, whatever its condition.

### Example 3: send the enemy to a trigger's area

```
addCommanderArea("enemy", "take", trigger("town").center, 300)
```

- `.center` is the [Position](../objects/Position.md) of the middle of the trigger's area.

## Notes

- Inside a trigger's own boxes, `thisTrigger` is shorter: see [thisTrigger](../functions/thisTrigger.md).
- The editor checks the id while you type.

## See also

[Trigger](../objects/Trigger.md), [thisTrigger](../functions/thisTrigger.md), [onTriggerActivated](../events/onTriggerActivated.md)
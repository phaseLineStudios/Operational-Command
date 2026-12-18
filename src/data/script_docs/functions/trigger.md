## What it does

Finds a trigger by its **id** and gives it back as a [[Trigger]]. With it you can ask what is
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

- [[Trigger.activate]] fires the trigger at once, whatever its condition.

### Example 3: send the enemy to a trigger's area

```
addCommanderArea("enemy", "take", trigger("town").center, 300)
```

- `.center` is the [[Position]] of the middle of the trigger's area.

## Notes

- Inside a trigger's own boxes, `thisTrigger` is shorter: see [[thisTrigger]].
- The editor checks the id while you type.

## See also

[[Trigger]], [[thisTrigger]], [[onTriggerActivated]]

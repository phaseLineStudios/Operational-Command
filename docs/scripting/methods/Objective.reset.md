# Objective.reset()

*[Objective](../objects/Objective.md) method*

Mark it pending again.

## How to write it

```syntax
objective.reset()
```

## What it does

Marks the objective **pending** (open) again, after it was completed or failed.

## Examples

### Example 1: the enemy retakes the town

```
// When it stops (of the trigger over the town)
objective("hold_town").reset()
radio("We have lost the town again!")
```

## See also

[Objective.complete()](../methods/Objective.complete.md), [Objective.fail()](../methods/Objective.fail.md)
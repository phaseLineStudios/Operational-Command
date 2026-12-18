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

[[Objective.complete]], [[Objective.fail]]

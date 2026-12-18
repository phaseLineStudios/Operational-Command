# Objective.fail()

*[Objective](../objects/Objective.md) method*

Mark it failed.

## How to write it

```syntax
objective.fail()
```

## What it does

Marks the objective **failed**. The event [onObjectiveFailed](../events/onObjectiveFailed.md) runs, and it counts against
the player in the debrief.

## Examples

### Example 1: too late

```
// Condition
return time() > 30 * 60 && objective("bridge").state == "pending"
```

and **When it fires**:

```
objective("bridge").fail()
radio("The bridge has been blown. We are too late.")
```

## See also

[Objective.complete()](../methods/Objective.complete.md), [Fail an objective when a unit is lost](../recipes/fail_if_unit_lost.md)
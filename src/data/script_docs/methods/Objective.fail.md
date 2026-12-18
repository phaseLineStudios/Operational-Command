## What it does

Marks the objective **failed**. The event [[onObjectiveFailed]] runs, and it counts against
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

[[Objective.complete]], [[fail_if_unit_lost]]

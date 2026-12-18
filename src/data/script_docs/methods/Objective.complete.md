## What it does

Marks the objective **completed**. The briefing on the table shows it ticked, the event
[[onObjectiveCompleted]] runs, and it counts for the player in the debrief.

## Examples

### Example 1

```
objective("bridge").complete()
```

### Example 2: completed only if it is still open

```
let o = objective("bridge")
if (o.state == "pending") {
    o.complete()
    radio("Objective Bridge complete.")
}
```

## Notes

- When every objective is completed or failed, the mission ends by itself a moment later.

## See also

[[Objective.fail]], [[Objective.reset]], [[objective]]

# Objective

An objective from the scenario's briefing. You get one from [[objective]] (by its id) or
[[objectives]] (all of them), and from the events [[onObjectiveCompleted]] and
[[onObjectiveFailed]].

```
let bridge = objective("bridge")
if (bridge.state == "pending") {
    bridge.complete()
}
```

When every objective is completed or failed, the mission ends by itself a moment later.

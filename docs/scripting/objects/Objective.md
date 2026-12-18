# Objective

*Object*

An objective from the scenario's briefing. You get one from [objective()](../functions/objective.md) (by its id) or
[objectives()](../functions/objectives.md) (all of them), and from the events [onObjectiveCompleted](../events/onObjectiveCompleted.md) and
[onObjectiveFailed](../events/onObjectiveFailed.md).

```
let bridge = objective("bridge")
if (bridge.state == "pending") {
    bridge.complete()
}
```

When every objective is completed or failed, the mission ends by itself a moment later.

## Fields

| Field | Kind | What it is |
|---|---|---|
| `id` | text | The objective's id in the briefing. |
| `title` | text | Its text in the briefing. |
| `state` | text | "pending", "completed" or "failed". |

## Methods

- [Objective.complete()](../methods/Objective.complete.md): Mark it completed.
- [Objective.fail()](../methods/Objective.fail.md): Mark it failed.
- [Objective.reset()](../methods/Objective.reset.md): Mark it pending again.

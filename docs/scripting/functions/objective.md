# objective()

*Mission*

The briefing objective with this id.

## How to write it

```syntax
objective(id)
```

**Gives back:** [Objective](../objects/Objective.md) or null

## What it does

Finds a briefing objective by its **id** (set in the scenario editor under Attributes ▸
Briefing ▸ Objectives) and gives it back as an [Objective](../objects/Objective.md). With it you can mark the
objective completed or failed, or read its state.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| id | text | the objective's id, exactly as in the briefing, e.g. `"bridge"` |

## Examples

### Example 1: complete an objective

```
objective("bridge").complete()
```

- `objective("bridge")` finds the objective with the id `bridge`.
- `.complete()` marks it completed; the briefing on the table shows it ticked.

### Example 2: only if it is still open

```
if (objective("bridge").state == "pending") {
    radio("We still need that bridge!")
}
```

- `.state` is `"pending"`, `"completed"` or `"failed"`.

### Example 3: keep it in a variable

```
let bridge = objective("bridge")
if (bridge.state == "pending" && time() > 1800) {
    bridge.fail()
    radio("Too late, the enemy has blown the bridge.")
}
```

## Notes

- The editor checks the id while you type: a red line saying *there is no objective "x" in
  the briefing* means a typo or a missing objective.
- An id that does not exist gives back `null`.

## Common mistakes

```wrong
objective("Take the bridge").complete()   // that is the title; use the id
```

## See also

[Objective](../objects/Objective.md), [objectives()](../functions/objectives.md), [onObjectiveCompleted](../events/onObjectiveCompleted.md)
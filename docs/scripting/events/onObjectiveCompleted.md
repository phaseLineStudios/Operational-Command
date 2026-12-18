# onObjectiveCompleted

*Event, written in the [mission script](../lessons/06_mission_script.md)*

An objective was completed.

## How to write it

```syntax
function onObjectiveCompleted(objective) {
    // what to do
}
```

## When it happens

When an objective is marked completed (by a script).

## What you get

| Value | Kind | What it is |
|---|---|---|
| objective | [Objective](../objects/Objective.md) | the objective |

## Examples

### Example 1

```
function onObjectiveCompleted(objective) {
    radio("Objective " + objective.title + " complete.")
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onObjectiveFailed](../events/onObjectiveFailed.md), [Objective.complete()](../methods/Objective.complete.md)
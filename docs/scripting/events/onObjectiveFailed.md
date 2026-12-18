# onObjectiveFailed

*Event, written in the [mission script](../lessons/06_mission_script.md)*

An objective failed.

## How to write it

```syntax
function onObjectiveFailed(objective) {
    // what to do
}
```

## When it happens

When an objective is marked failed.

## What you get

| Value | Kind | What it is |
|---|---|---|
| objective | [Objective](../objects/Objective.md) | the objective |

## Examples

### Example 1

```
function onObjectiveFailed(objective) {
    radio("We failed: " + objective.title + ".")
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onObjectiveCompleted](../events/onObjectiveCompleted.md), [Objective.fail()](../methods/Objective.fail.md)
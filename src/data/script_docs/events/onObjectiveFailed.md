## When it happens

When an objective is marked failed.

## What you get

| Value | Kind | What it is |
|---|---|---|
| objective | [[Objective]] | the objective |

## Examples

### Example 1

```
function onObjectiveFailed(objective) {
    radio("We failed: " + objective.title + ".")
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onObjectiveCompleted]], [[Objective.fail]]

## When it happens

When an objective is marked completed (by a script).

## What you get

| Value | Kind | What it is |
|---|---|---|
| objective | [[Objective]] | the objective |

## Examples

### Example 1

```
function onObjectiveCompleted(objective) {
    radio("Objective " + objective.title + " complete.")
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onObjectiveFailed]], [[Objective.complete]]

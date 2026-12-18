## When it happens

When engineers finish (or give up on) a task.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the engineer unit |
| task | text | `"mine"`, `"demolition"`, `"bridge"` or `"clear"` |
| succeeded | true/false | whether it worked |

## Examples

### Example 1

```
function onEngineerTaskDone(unit, task, succeeded) {
    if (task == "bridge" && succeeded) {
        radio("The bridge is ready. Cross now.")
    } else if (!succeeded) {
        unit.say("We could not finish the " + task + ".")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[bridgesBuilt]]

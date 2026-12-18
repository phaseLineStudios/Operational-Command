# onEngineerTaskDone

*Event, written in the [mission script](../lessons/06_mission_script.md)*

Engineers finished a task: "mine", "demolition", "bridge" or "clear".

## How to write it

```syntax
function onEngineerTaskDone(unit, task, succeeded) {
    // what to do
}
```

## When it happens

When engineers finish (or give up on) a task.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the engineer unit |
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

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[bridgesBuilt()](../functions/bridgesBuilt.md)
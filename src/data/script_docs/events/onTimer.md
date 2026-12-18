## When it happens

When a timer set with [[setTimer]] goes off.

## What you get

| Value | Kind | What it is |
|---|---|---|
| name | text | the timer's name, as given to setTimer |

## Examples

### Example 1: several timers, one handler

```
setTimer("artillery", 120)
setTimer("reinforcements", 600)

function onTimer(name) {
    if (name == "artillery") {
        radio("Enemy artillery is registering on the ridge.")
    } else if (name == "reinforcements") {
        radio("Reinforcements have arrived at the rear.")
    }
}
```

- One `onTimer` handles every timer; the name tells them apart.

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[setTimer]], [[clearTimer]]

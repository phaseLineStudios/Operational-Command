## When it happens

When an active trigger's area test or condition stops holding (its **When it stops** box runs too).

## What you get

| Value | Kind | What it is |
|---|---|---|
| trigger | [[Trigger]] | the trigger |

## Examples

### Example 1

```
function onTriggerDeactivated(trigger) {
    if (trigger.id == "town") {
        radio("We have been pushed out of the town!")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onTriggerActivated]]

## When it happens

When any trigger fires, right after its **When it fires** box started.

## What you get

| Value | Kind | What it is |
|---|---|---|
| trigger | [[Trigger]] | the trigger that fired |

## Examples

### Example 1

```
function onTriggerActivated(trigger) {
    print("trigger fired:", trigger.id, "at", time())
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].
- Usually you put the reaction in the trigger's own box instead; this is handy to log or count triggers in one place.

## See also

[[onTriggerDeactivated]], [[Trigger]]

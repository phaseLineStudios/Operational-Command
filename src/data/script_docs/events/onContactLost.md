## When it happens

When a unit loses sight of an enemy it saw.

## What you get

| Value | Kind | What it is |
|---|---|---|
| observer | [[Unit]] | the unit that saw it |
| target | [[Unit]] | the enemy now out of sight |

## Examples

### Example 1

```
function onContactLost(observer, target) {
    if (observer.callsign == "SCOUT") {
        observer.say("Lost sight of the enemy " + target.title + ".")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onContactGained]]

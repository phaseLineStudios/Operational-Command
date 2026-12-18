## When it happens

When a unit spots an enemy unit it did not see before.

## What you get

| Value | Kind | What it is |
|---|---|---|
| observer | [[Unit]] | the unit that sees |
| target | [[Unit]] | the enemy it sees |

## Examples

### Example 1: first contact

```
let reported = false

function onContactGained(observer, target) {
    if (!reported && observer.playable) {
        reported = true
        observer.say("Contact! " + target.title + " at " + target.grid + ".")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].
- Happens often; use a variable to react only once.

## See also

[[onContactLost]], [[first_contact]]

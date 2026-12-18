## When it happens

When a fire mission is confirmed: guns are about to fire.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [[Unit]] | the unit firing |
| target | [[Position]] | where the rounds will land |

## Examples

### Example 1: warn friendly units

```
function onFireMission(unit, target) {
    let near = unitsInArea("friend", target, pos(400, 400), "circle")
    if (near.length > 0) {
        radio("Check fire! Friendly units near the target!")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onRoundsLanded]], [[artilleryCalls]]

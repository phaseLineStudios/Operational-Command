## What it does

Gives back a [[List]] of the values in an object you made.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| object | object | an object made with `{ }` |

## Examples

### Example 1: add them up

```
let losses = {ALPHA: 2, BRAVO: 1}
let total = 0
for (let n of Object.values(losses)) {
    total += n
}
radio("Total losses: " + total)
```

## See also

[[Object.keys]], [[Object]]

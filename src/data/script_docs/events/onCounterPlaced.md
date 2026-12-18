## When it happens

When the player places a unit counter on the map.

## What you get

| Value | Kind | What it is |
|---|---|---|
| count | number | how many counters are on the map now |

## Examples

### Example 1

```
function onCounterPlaced(count) {
    if (count == 1) {
        showDialog("Counters mark what you know about the enemy.")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[counterCount]]

## When it happens

When the player adds a pen stroke to the map. Erasing does not count.

## What you get

| Value | Kind | What it is |
|---|---|---|
| count | number | how many strokes are on the map now |

## Examples

### Example 1

```
function onDrawing(count) {
    if (count == 1) {
        showDialog("Nice. Drawings help you plan, the units do not see them.")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[drawingCount]]

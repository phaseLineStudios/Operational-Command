# onDrawing

*Event, written in the [mission script](../lessons/06_mission_script.md)*

The player drew on the map; count is the strokes there now.

## How to write it

```syntax
function onDrawing(count) {
    // what to do
}
```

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

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[drawingCount()](../functions/drawingCount.md)
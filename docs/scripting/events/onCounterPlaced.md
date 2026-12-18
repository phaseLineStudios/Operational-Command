# onCounterPlaced

*Event, written in the [mission script](../lessons/06_mission_script.md)*

The player placed a unit counter; count is the counters now.

## How to write it

```syntax
function onCounterPlaced(count) {
    // what to do
}
```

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

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[counterCount()](../functions/counterCount.md)
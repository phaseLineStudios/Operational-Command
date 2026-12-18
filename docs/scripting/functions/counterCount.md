# counterCount()

*Player actions*

Unit counters the player placed on the table.

## How to write it

```syntax
counterCount()
```

**Gives back:** number

## What it does

Gives back how many unit counters the player has placed on the table map.

## Examples

### Example 1: tutorial step

```
showDialog("Take a counter from the drawer and place it on the map.", {pointAt: "%UnitCounterDrawer"})
while (counterCount() == 0) {
    sleepReal(0.5)
}
```

## See also

[onCounterPlaced](../events/onCounterPlaced.md), [drawingCount()](../functions/drawingCount.md)
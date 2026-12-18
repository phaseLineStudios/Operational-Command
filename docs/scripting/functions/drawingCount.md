# drawingCount()

*Player actions*

Strokes the player drew on the map.

## How to write it

```syntax
drawingCount()
```

**Gives back:** number

## What it does

Gives back how many pen strokes are on the map right now. It goes up when the player draws and
down when they erase.

## Examples

### Example 1: wait for the player to draw

```
showDialog("Draw your route on the map with a pen.", {pointAt: "%Map"})
while (drawingCount() == 0) {
    sleepReal(0.5)
}
showDialog("Good route.")
```

## See also

[onDrawing](../events/onDrawing.md), [counterCount()](../functions/counterCount.md), [A step-by-step tutorial](../recipes/tutorial_steps.md)
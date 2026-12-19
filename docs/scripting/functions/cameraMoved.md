# cameraMoved()

*Player actions*

Metres the player moved the view over the table (W A S D keys); 1 is a short move.

## How to write it

```syntax
cameraMoved()
```

**Gives back:** number

## What it does

Gives back how many metres the player has moved the view over the table with the movement keys
(W A S D unless rebound) since the mission opened. The view moves about one metre a second, so
1 is a short move.

## Examples

### Example 1: wait for the player to look around

```
showDialog("Move the view with W A S D.", {wait: true})
while (cameraMoved() < 1) {
    sleepReal(0.5)
}
showDialog("Good.")
```

## See also

[cameraZooms()](../functions/cameraZooms.md), [drawingCount()](../functions/drawingCount.md), [A step-by-step tutorial](../recipes/tutorial_steps.md)
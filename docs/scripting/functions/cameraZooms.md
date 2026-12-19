# cameraZooms()

*Player actions*

Times the player zoomed the view in or out.

## How to write it

```syntax
cameraZooms()
```

**Gives back:** number

## What it does

Gives back how many times the player has turned the mouse wheel to zoom the view in or out since
the mission opened.

## Examples

### Example 1: wait for the player to zoom

```
showDialog("Turn the mouse wheel to zoom in on the map.", {wait: true, pointAt: "%Map"})
let before = cameraZooms()
while (cameraZooms() < before + 2) {
    sleepReal(0.5)
}
showDialog("Good.")
```

## See also

[cameraMoved()](../functions/cameraMoved.md), [A step-by-step tutorial](../recipes/tutorial_steps.md)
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

[[cameraZooms]], [[drawingCount]], [[tutorial_steps]]

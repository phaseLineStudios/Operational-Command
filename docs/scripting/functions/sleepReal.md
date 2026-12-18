# sleepReal()

*Waits and timers*

Wait this many real seconds, also while the clock stands.

## How to write it

```syntax
sleepReal(seconds)
```

## What it does

Makes the script wait for some **real** seconds, then go on. Unlike [sleep()](../functions/sleep.md) it also counts
while the game is paused or before the mission started, which is what tutorials need.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| seconds | number | how long to wait, in real seconds |

## Examples

### Example 1: wait for the player while the clock stands

```
showDialog("Open the briefing folder.", {pointAt: "%BriefingDoc"})
sleepReal(10)
showDialog("Read the mission, then start the clock.", {pointAt: "%Clock"})
```

## See also

[sleep()](../functions/sleep.md), [A step-by-step tutorial](../recipes/tutorial_steps.md)
# sleep()

*Waits and timers*

Wait this many mission seconds, then go on.

## How to write it

```syntax
sleep(seconds)
```

## What it does

Makes the script wait for some seconds of **mission time**, then go on with the next line.
Only this script waits; the rest of the game and other scripts carry on.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| seconds | number | how long to wait, in mission seconds |

## Examples

### Example 1: a pause between two messages

```
radio("Fire mission, grid 452 318.")
sleep(30)
radio("Rounds complete.")
```

### Example 2: check something every ten seconds

```
while (thisTrigger.countInside("enemy") > 0) {
    sleep(10)
}
radio("Area is clear.")
```

- The loop asks every ten seconds; without the `sleep` it would never let time pass.

### Example 3: minutes

```
sleep(5 * 60)   // five minutes
```

## Notes

- Mission time stops while the game is paused and runs faster at higher speed. Use
  [sleepReal()](../functions/sleepReal.md) to wait real seconds instead.
- A sleeping script goes on even in the middle of a loop or a function.
- Not allowed in a Condition box: a condition must answer at once.
- For something that should happen later *without* holding up the script, use
  [setTimer()](../functions/setTimer.md).

## Common mistakes

```wrong
return sleep(10)   // in a Condition: conditions cannot wait
```

## See also

[sleepReal()](../functions/sleepReal.md), [setTimer()](../functions/setTimer.md), [Waiting and timing](../lessons/10_waiting.md)
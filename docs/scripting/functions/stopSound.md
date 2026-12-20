# stopSound()

*Sounds*

Stop a sound playSound or playSound3D started.

## How to write it

```syntax
stopSound(name)
```

## What it does

Stops a sound that [playSound()](../functions/playSound.md) started, also one that loops.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| name | text | the name given to [playSound()](../functions/playSound.md) |

## Examples

### Example 1

```
playSound("sfx_distant_combat_loop", {loop: true})
sleep(30)
stopSound("sfx_distant_combat_loop")
```

## See also

[playSound()](../functions/playSound.md)
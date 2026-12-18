## What it does

Stops a sound that [[playSound]] started, also one that loops.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| name | text | the name given to [[playSound]] |

## Examples

### Example 1

```
playSound("sfx_distant_combat_loop", {loop: true})
sleep(30)
stopSound("sfx_distant_combat_loop")
```

## See also

[[playSound]]

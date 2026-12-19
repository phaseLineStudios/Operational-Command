## What it does

Its troops get out of their vehicles and stay on foot, also when it moves, until
[[Unit.mountUp]]. The whole unit then moves at walking pace. Gives false when the unit is out
of action.

Left alone, troops get out by themselves when their unit defends, scouts or comes under fire
standing still, and get back in when it moves.

## Examples

### Example 1: clear the village on foot

```
let alpha = unit("ALPHA")
alpha.dismount()
radio("Alpha, dismount and clear the village on foot.")
```

## See also

[[Unit.mountUp]], [[Unit]]

# Unit.mountUp()

*[Unit](../objects/Unit.md) method*

Its troops get in where there is room, until it next moves.

## How to write it

```syntax
unit.mountUp()
```

**Gives back:** true/false

## What it does

Its troops get into its vehicles where there is room: their own vehicle type first, then any
that can still drive. They stay in until the unit next moves; from then on they get in and out
by themselves again. Troops with no room stay on foot. Gives false when the unit is out of
action.

## Examples

### Example 1: mount up and move out

```
let alpha = unit("ALPHA")
alpha.mountUp()
radio("Alpha, mount up, we move in five.")
```

## See also

[Unit.dismount()](../methods/Unit.dismount.md), [Unit](../objects/Unit.md)
# Unit.takeFromCommander()

*[Unit](../objects/Unit.md) method*

Take it from its side's commander; it holds where it is.

## How to write it

```syntax
unit.takeFromCommander()
```

**Gives back:** true/false

## What it does

Takes the unit away from its side's computer commander: the commander stops moving it and it
holds where it is. Gives back `true` if it worked.

## Examples

### Example 1: keep a unit back

```
// mission script: this battery stays put whatever the commander plans
unit("SERGEI").takeFromCommander()
```

## See also

[Unit.giveToCommander()](../methods/Unit.giveToCommander.md)
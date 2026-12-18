# Unit.giveToCommander()

*[Unit](../objects/Unit.md) method*

Hand it to its side's commander now; its remaining tasks are dropped.

## How to write it

```syntax
unit.giveToCommander()
```

**Gives back:** true/false

## What it does

Hands the unit to its side's computer commander. Any tasks it still had from the scenario are
dropped; from now on the commander decides what it does. Gives back `true` if it worked.

It does not work on the player's own units (gives back `false`).

## Examples

### Example 1: the reserve joins the fight

```
// When it fires
unit("BORIS").giveToCommander()
unit("IVAN").giveToCommander()
radio("Intel: the enemy reserve is moving.")
```

## See also

[Unit.takeFromCommander()](../methods/Unit.takeFromCommander.md), [setPosture()](../functions/setPosture.md), [addCommanderArea()](../functions/addCommanderArea.md)
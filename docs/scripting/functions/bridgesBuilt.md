# bridgesBuilt()

*Player actions*

Bridges the player's engineers finished.

## How to write it

```syntax
bridgesBuilt()
```

**Gives back:** number

## What it does

Gives back how many bridges the player's engineers have finished in this mission.

## Examples

### Example 1: an objective for bridging

```
// Condition
return bridgesBuilt() >= 1
```

and in **When it fires**:

```
objective("bridge").complete()
radio("Bridge is up. All units, cross now.")
```

## See also

[onEngineerTaskDone](../events/onEngineerTaskDone.md), [artilleryCalls()](../functions/artilleryCalls.md)
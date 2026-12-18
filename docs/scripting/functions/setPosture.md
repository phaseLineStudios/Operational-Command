# setPosture()

*Commanders*

Set a side's commander posture: side "friend" or "enemy", posture "defend", "attack", "delay" or "screen".

## How to write it

```syntax
setPosture(side, posture)
```

**Gives back:** true/false

## What it does

Changes the overall plan of a side's computer **commander**: whether it defends, attacks,
delays or screens. The commander replans at once with its units.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| side | text | `"enemy"` or `"friend"` |
| posture | text | `"defend"`, `"attack"`, `"delay"` or `"screen"` |

**Gives back** `true` if it worked, `false` if that side has no commander or the posture is
misspelled.

## Examples

### Example 1: the enemy attacks after 20 minutes

```
// mission script
setTimer("attack", 20 * 60)

function onTimer(name) {
    if (name == "attack") {
        setPosture("enemy", "attack")
    }
}
```

### Example 2: the enemy falls back when it is weak

```
// Condition
return units("enemy").length < 4
```

with **When it fires**:

```
setPosture("enemy", "delay")
```

## Notes

- The commander only moves units it has been given. Units with their own tasks keep to them
  until you hand them over with [Unit.giveToCommander()](../methods/Unit.giveToCommander.md).
- The starting posture is set in the scenario editor (Attributes ▸ Commanders).

## See also

[addCommanderArea()](../functions/addCommanderArea.md), [clearCommanderAreas()](../functions/clearCommanderAreas.md), [Unit.giveToCommander()](../methods/Unit.giveToCommander.md)
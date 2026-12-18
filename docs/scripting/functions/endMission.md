# endMission()

*Mission*

End the mission now; the outcome follows the objectives.

## How to write it

```syntax
endMission()
```

## What it does

Ends the mission at once and goes to the debrief. The debrief scores the mission from the
objectives completed and failed, the losses and the time taken.

## Examples

### Example 1: end after the objective is done

```
objective("bridge").complete()
radio("Bridge secured. Mission complete, return to base.")
sleep(8)       // give the player time to hear the message
endMission()
```

### Example 2: end when everything is lost

```
// mission script
function onUnitDestroyed(unit) {
    if (units("player").length == 0) {
        radio("We have no units left.")
        endMission()
    }
}
```

- [units()](../functions/units.md) with `"player"` gives the player's units still fighting.
- `.length == 0` asks *are there none left?*

## Notes

- You often do not need it: when **every** objective is completed or failed, the mission
  ends by itself a moment later.
- [onMissionEnd](../events/onMissionEnd.md) still runs after `endMission()`.
- Put `endMission()` last: the rest of that script still runs up to its next wait, and
  every script that is waiting stops for good.

## See also

[Objective.complete()](../methods/Objective.complete.md), [Objective.fail()](../methods/Objective.fail.md), [onMissionEnd](../events/onMissionEnd.md)
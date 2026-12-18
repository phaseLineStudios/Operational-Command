# Radio message when the player reaches a place

HQ speaks the moment one of the player's units enters an area.

## Set up

1. Place a trigger over the place and double-click it.
2. **Fires when**: *Player Inside*. **Only once**: ticked (so it speaks only the first time).
3. In **When it fires**:

```
radio("Bravo Six, you are at the phase line. Hold there and report.")
```

## Variations

Let the unit that arrived answer, by finding the first player unit in the area:

```
radio("Report when in position.")
sleep(5)
let here = thisTrigger.unitsInside("player")
if (here.length > 0) {
    here[0].say("In position at " + here[0].grid + ".")
}
```

Point at the area with a message box instead of the radio:

```
showDialog("This is the crossroads. Hold it.", {at: thisTrigger.center, pause: true})
```

**Uses:** [radio()](../functions/radio.md), [Trigger.unitsInside()](../methods/Trigger.unitsInside.md), [Unit.say()](../methods/Unit.say.md), [showDialog()](../functions/showDialog.md).
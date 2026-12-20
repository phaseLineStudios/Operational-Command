# playSound()

*Sounds*

Play a sound from the game's audio folder, named without folder or ending. Options: {loop: true} repeats it until stopSound, {volume: -6} in decibels.

## How to write it

```syntax
playSound(name, options?)
```

## What it does

Plays a sound from the game's `audio` folder, such as distant artillery, jets or sirens. Name
it without folder or file ending: `audio/sfx/sfx_distant_artillery_impact.wav` is
`"sfx_distant_artillery_impact"`. The sound is heard in the tent, not over the radio.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| name | text | the sound's file name, without folder or ending |
| options | object, optional | `{loop: true}`: repeat until [stopSound()](../functions/stopSound.md); `{volume: -6}`: louder or quieter, in decibels |

## Examples

### Example 1: a distant impact

```
playSound("sfx_distant_artillery_impact")
```

### Example 2: fighting far away, for a minute

```
playSound("sfx_distant_combat_loop", {loop: true, volume: -10})
sleep(60)
stopSound("sfx_distant_combat_loop")
```

## Notes

- To add a sound, put a `.wav`, `.ogg` or `.mp3` file anywhere in the `audio` folder.
- Playing a sound that is already playing starts it again.

## Common mistakes

```wrong
playSound("audio/sfx/sfx_distant_artillery_impact.wav")   // no folder, no ending
```

## See also

[playSound3D()](../functions/playSound3D.md), [stopSound()](../functions/stopSound.md)
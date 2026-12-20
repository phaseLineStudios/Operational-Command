# playSound3D()

*Sounds*

Play a sound from a direction outside the tent: azimuth in degrees (0 north, 90 east), elevation in degrees above the horizon, distance in metres (further is quieter and duller). Options as playSound.

## How to write it

```syntax
playSound3D(name, azimuth, elevation, distance, options?)
```

## What it does

Plays a sound from a place outside the tent, so it is heard from that direction: a siren in a
town to the east, a helicopter over the hill behind. Name the sound as for [playSound()](../functions/playSound.md).
The further away, the quieter and duller it sounds. The game's distant sounds are recorded
from about 500 m: at 500 m they play at their own volume, at 1000 m 6 dB quieter.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| name | text | the sound's file name, without folder or ending |
| azimuth | number | the direction in degrees: 0 north (the top of the map), 90 east, 180 south, 270 west |
| elevation | number | degrees above the horizon: 0 on the ground, 30 for something high in the sky |
| distance | number | metres from the tent |
| options | object, optional | `{loop: true}`: repeat until [stopSound()](../functions/stopSound.md); `{volume: -6}`: louder or quieter, in decibels |

## Examples

### Example 1: a town's air raid siren, east, for three minutes

```
playSound3D("sfx_distant_siren_air_raid", 90, 2, 1500, {loop: true})
setTimer("siren", 180)

function onTimer(name) {
    if (name == "siren") {
        stopSound("sfx_distant_siren_air_raid")
    }
}
```

### Example 2: a helicopter somewhere to the south-west

```
playSound3D("sfx_distant_helicopter", 225, 10, 800)
```

## Notes

- The direction is fixed when the sound starts: it does not follow the camera.
- Playing the same sound again moves it to the new place.

## Common mistakes

```wrong
playSound3D("sfx_distant_siren_air_raid", {azimuth: 90, distance: 1500})   // three numbers, in order
```

## See also

[playSound()](../functions/playSound.md), [stopSound()](../functions/stopSound.md)
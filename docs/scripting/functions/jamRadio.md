# jamRadio()

*Radio and dialogs*

Jam the radio net: orders are lost in the noise and calls wait. 0 ends it.

## How to write it

```syntax
jamRadio(seconds)
```

## What it does

Jams the radio net for a number of seconds. Loud static covers it: whatever the player says
is lost in the noise (no unit hears an order), and calls from units and stations wait until it
clears. `jamRadio(0)` ends it at once.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| seconds | number | how long the jamming lasts, in real seconds |

## Examples

### Example 1: a minute of jamming, then an explanation

```
jamRadio(60)
sleepReal(60)
radio("Sabre 6, Range Control. Lost you for a while there. Atmospherics, over.", {from: "RANGE CONTROL"})
```

### Example 2: bursts of noise

```
for (let i = 0; i < 3; i++) {
    jamRadio(8)
    sleepReal(20)
}
```

## Notes

- The seconds are real seconds, like the radio itself: jamming does not speed up with the
  mission clock.
- [isJammed()](../functions/isJammed.md) tells whether the net is jammed now.

## See also

[isJammed()](../functions/isJammed.md), [radio()](../functions/radio.md), [sleepReal()](../functions/sleepReal.md)
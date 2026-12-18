# Math

*Object*

`Math` holds number functions: rounding, the smallest or largest of several numbers, random
numbers. Write `Math.` and the function's name:

```
let men = Math.round(unit("ALPHA").strength * 0.5)
let delay = Math.randomInt(60, 180)   // a random number of seconds from 60 to 180
setTimer("ambush", delay)
```

Random numbers come from the mission's own dice, so a replay of the same mission gives the
same numbers.

## Fields

| Field | Kind | What it is |
|---|---|---|
| `PI` | number | 3.14159... |

## Methods

- [Math.floor()](../methods/Math.floor.md): The whole number at or below x.
- [Math.ceil()](../methods/Math.ceil.md): The whole number at or above x.
- [Math.round()](../methods/Math.round.md): x rounded to the nearest whole number.
- [Math.abs()](../methods/Math.abs.md): x without its sign.
- [Math.sqrt()](../methods/Math.sqrt.md): The square root of x.
- [Math.pow()](../methods/Math.pow.md): x to the power.
- [Math.min()](../methods/Math.min.md): The smallest of the numbers.
- [Math.max()](../methods/Math.max.md): The largest of the numbers.
- [Math.clamp()](../methods/Math.clamp.md): x kept between low and high.
- [Math.random()](../methods/Math.random.md): A random number from 0 up to 1.
- [Math.randomInt()](../methods/Math.randomInt.md): A random whole number from low to high (both may come).

# Math

`Math` holds number functions: rounding, the smallest or largest of several numbers, random
numbers. Write `Math.` and the function's name:

```
let men = Math.round(unit("ALPHA").strength * 0.5)
let delay = Math.randomInt(60, 180)   // a random number of seconds from 60 to 180
setTimer("ambush", delay)
```

Random numbers come from the mission's own dice, so a replay of the same mission gives the
same numbers.

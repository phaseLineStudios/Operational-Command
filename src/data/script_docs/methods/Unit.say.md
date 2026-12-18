## What it does

The unit speaks the text on the radio, in its own voice, as if it were calling HQ. The player
hears it and it is written in the transcript.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| text | text | what the unit says |

## Examples

### Example 1

```
unit("BRAVO").say("Bravo, contact front, two tanks.")
```

### Example 2: every unit in the area reports

```
for (let u of thisTrigger.unitsInside("player")) {
    u.say(u.callsign + " at the objective.")
    sleep(3)
}
```

## Notes

- HQ itself speaks with [[radio]].
- Messages queue up and are spoken one at a time.

## See also

[[radio]], [[Unit]]

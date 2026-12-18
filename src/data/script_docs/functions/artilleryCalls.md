## What it does

Gives back how many fire missions the player has called in and had confirmed.

## Examples

### Example 1: tutorial check

```
// Condition
return artilleryCalls() > 0
```

## Notes

- Fire missions by the computer commander's guns do not count, only the player's.
- The event [[onFireMission]] tells you about every confirmed fire mission as it happens.

## See also

[[onFireMission]], [[onRoundsLanded]]

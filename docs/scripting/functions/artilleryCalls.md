# artilleryCalls()

*Player actions*

Fire missions the player had confirmed.

## How to write it

```syntax
artilleryCalls()
```

**Gives back:** number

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
- The event [onFireMission](../events/onFireMission.md) tells you about every confirmed fire mission as it happens.

## See also

[onFireMission](../events/onFireMission.md), [onRoundsLanded](../events/onRoundsLanded.md)
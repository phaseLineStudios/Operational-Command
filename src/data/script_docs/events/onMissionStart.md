## When it happens

Once, when the mission clock runs for the first time (the player starts the mission). Lines at the top level of the mission script run earlier, when the mission loads.

## Examples

### Example 1: a welcome message

```
function onMissionStart() {
    radio("All units, this is HQ. Operation is go. Good luck.")
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].
- A good place for messages that should come when the battle begins, not while the player reads the briefing.

## See also

[[onMissionEnd]], [[missionState]]

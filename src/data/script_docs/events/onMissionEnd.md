## When it happens

Once, when the mission ends: because every objective was decided, or [[endMission]] was called. Waiting ([[sleep]]) does not work here any more: the mission is over.

## Examples

### Example 1: a last log line

```
function onMissionEnd() {
    print("mission ended after", time(), "seconds")
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onMissionStart]], [[endMission]]

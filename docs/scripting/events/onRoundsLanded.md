# onRoundsLanded

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A fire mission's rounds landed (splash).

## How to write it

```syntax
function onRoundsLanded(unit, target) {
    // what to do
}
```

## When it happens

When the rounds of a fire mission land.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit that fired |
| target | [Position](../objects/Position.md) | where they landed |

## Examples

### Example 1

```
function onRoundsLanded(unit, target) {
    if (trigger("town").contains(target)) {
        radio("Splash in the town.")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onFireMission](../events/onFireMission.md)
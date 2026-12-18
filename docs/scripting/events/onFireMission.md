# onFireMission

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A fire mission was confirmed: the unit firing and the target position.

## How to write it

```syntax
function onFireMission(unit, target) {
    // what to do
}
```

## When it happens

When a fire mission is confirmed: guns are about to fire.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit firing |
| target | [Position](../objects/Position.md) | where the rounds will land |

## Examples

### Example 1: warn friendly units

```
function onFireMission(unit, target) {
    let near = unitsInArea("friend", target, pos(400, 400), "circle")
    if (near.length > 0) {
        radio("Check fire! Friendly units near the target!")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onRoundsLanded](../events/onRoundsLanded.md), [artilleryCalls()](../functions/artilleryCalls.md)
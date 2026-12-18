# onUnitSurrendered

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A unit surrendered.

## How to write it

```syntax
function onUnitSurrendered(unit) {
    // what to do
}
```

## When it happens

When a unit surrenders. It is out of the fight, like a destroyed unit.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit that surrendered |

## Examples

### Example 1

```
function onUnitSurrendered(unit) {
    if (unit.side == "enemy") {
        radio(unit.title + " has surrendered. Send them to the rear.")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onUnitDestroyed](../events/onUnitDestroyed.md)
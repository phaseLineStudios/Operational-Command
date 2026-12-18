# onMoraleChanged

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A unit's morale changed to "steady", "shaken" or "broken".

## How to write it

```syntax
function onMoraleChanged(unit, morale) {
    // what to do
}
```

## When it happens

When a unit's morale changes.

## What you get

| Value | Kind | What it is |
|---|---|---|
| unit | [Unit](../objects/Unit.md) | the unit |
| morale | text | `"steady"`, `"shaken"` or `"broken"` |

## Examples

### Example 1

```
function onMoraleChanged(unit, morale) {
    if (unit.playable && morale == "broken") {
        unit.say("We cannot hold! Falling back!")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[Unit](../objects/Unit.md), [onUnitDamaged](../events/onUnitDamaged.md)
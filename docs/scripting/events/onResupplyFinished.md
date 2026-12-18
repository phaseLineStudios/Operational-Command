# onResupplyFinished

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A supply unit finished resupplying another unit.

## How to write it

```syntax
function onResupplyFinished(supplier, receiver) {
    // what to do
}
```

## When it happens

When a supply unit has finished resupplying another unit.

## What you get

| Value | Kind | What it is |
|---|---|---|
| supplier | [Unit](../objects/Unit.md) | the supply unit |
| receiver | [Unit](../objects/Unit.md) | the unit that got supplies |

## Examples

### Example 1

```
function onResupplyFinished(supplier, receiver) {
    receiver.say(receiver.callsign + " resupplied, ready to go.")
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onSupplierEmpty](../events/onSupplierEmpty.md)
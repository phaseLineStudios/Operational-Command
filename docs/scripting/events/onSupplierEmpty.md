# onSupplierEmpty

*Event, written in the [mission script](../lessons/06_mission_script.md)*

A supply unit ran out.

## How to write it

```syntax
function onSupplierEmpty(supplier) {
    // what to do
}
```

## When it happens

When a supply unit has nothing left to give.

## What you get

| Value | Kind | What it is |
|---|---|---|
| supplier | [Unit](../objects/Unit.md) | the empty supply unit |

## Examples

### Example 1

```
function onSupplierEmpty(supplier) {
    if (supplier.playable) {
        supplier.say("We are empty. Returning to the depot.")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[onResupplyFinished](../events/onResupplyFinished.md)
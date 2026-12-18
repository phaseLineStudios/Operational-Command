## When it happens

When a supply unit has finished resupplying another unit.

## What you get

| Value | Kind | What it is |
|---|---|---|
| supplier | [[Unit]] | the supply unit |
| receiver | [[Unit]] | the unit that got supplies |

## Examples

### Example 1

```
function onResupplyFinished(supplier, receiver) {
    receiver.say(receiver.callsign + " resupplied, ready to go.")
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onSupplierEmpty]]

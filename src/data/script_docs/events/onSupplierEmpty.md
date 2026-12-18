## When it happens

When a supply unit has nothing left to give.

## What you get

| Value | Kind | What it is |
|---|---|---|
| supplier | [[Unit]] | the empty supply unit |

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

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[onResupplyFinished]]

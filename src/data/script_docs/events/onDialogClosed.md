## When it happens

When the player closes a message shown with [[showDialog]].

## What you get

| Value | Kind | What it is |
|---|---|---|
| text | text | the message that was closed |

## Examples

### Example 1

```
function onDialogClosed(text) {
    if (text.startsWith("Welcome")) {
        radio("Commander, the units await your orders.")
    }
}
```

## Notes

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[showDialog]]

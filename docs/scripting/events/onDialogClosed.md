# onDialogClosed

*Event, written in the [mission script](../lessons/06_mission_script.md)*

The player closed a dialog; text is what it said.

## How to write it

```syntax
function onDialogClosed(text) {
    // what to do
}
```

## When it happens

When the player closes a message shown with [showDialog()](../functions/showDialog.md).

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

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[showDialog()](../functions/showDialog.md)
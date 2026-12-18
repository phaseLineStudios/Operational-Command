# radio()

*Radio and dialogs*

HQ says the text on the radio net. A unit speaks with unit(...).say(text).

## How to write it

```syntax
radio(text)
```

## What it does

HQ speaks the text on the radio net. The player hears it (with the radio's voice) and it is
written in the transcript on the table.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| text | text | what HQ says |

## Examples

### Example 1: a simple message

```
radio("All units, this is HQ. Weapons free.")
```

### Example 2: with numbers in it

```
radio("Enemy strength estimated at " + units("enemy").length + " units.")
```

- `+` joins the pieces into one text.

### Example 3: one message after another

```
radio("Artillery is on its way.")
sleep(20)
radio("Shot, over.")
```

## Notes

- Messages queue up and are spoken one at a time, so several radio calls in a row are fine.
- To make one of the units speak instead of HQ, use [Unit.say()](../methods/Unit.say.md).
- Numbers and other values are turned into text by themselves.

## Common mistakes

```wrong
radio(All units hold)   // text needs quote marks
```

## See also

[Unit.say()](../methods/Unit.say.md), [showDialog()](../functions/showDialog.md), [onRadio](../events/onRadio.md), [lastRadio()](../functions/lastRadio.md)
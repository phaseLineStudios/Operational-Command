# radio()

*Radio and dialogs*

HQ says the text on the radio net. Options: {from: "RANGE CONTROL"} names another station, {voice: "norman"} speaks in another voice. A unit speaks with unit(...).say(text).

## How to write it

```syntax
radio(text, options?)
```

## What it does

HQ speaks the text on the radio net. The player hears it (with the radio's voice) and it is
written in the transcript on the table. Another station can speak instead, such as a range
control, a neighbouring unit or an umpire. Each station gets a voice no unit or other station
has, unless you choose one.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| text | text | what HQ says |
| options | object, optional | `{from: "RANGE CONTROL"}`: who speaks, shown in the transcript; `{voice: "norman"}`: the voice, one of those in the editor's Radio voice list (`"ryan"` is HQ's) |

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

### Example 4: another station, in another voice

```
radio("Sabre 6, this is Range Control, radio check, over.", {from: "RANGE CONTROL", voice: "norman"})
```

## Notes

- Messages queue up and are spoken one at a time, so several radio calls in a row are fine.
- To make one of the units speak instead of HQ, use [Unit.say()](../methods/Unit.say.md).
- A unit's voice is set in the editor (Radio voice); left empty, it gets one no other unit has.
- Numbers and other values are turned into text by themselves.

## Common mistakes

```wrong
radio(All units hold)   // text needs quote marks
```

## See also

[Unit.say()](../methods/Unit.say.md), [showDialog()](../functions/showDialog.md), [onRadio](../events/onRadio.md), [lastRadio()](../functions/lastRadio.md), [jamRadio()](../functions/jamRadio.md)
# showDialog()

*Radio and dialogs*

Show a message. Options: {pause: true} stops the clock while it is up, {wait: true} holds the script until it is closed, {at: pos(x, y)} points it at the map, {pointAt: "%Radio"} at a table item.

## How to write it

```syntax
showDialog(text, options?)
```

## What it does

Shows a message box on screen with an OK button. It can stop the clock while it is up, make
the script wait until the player presses OK, and draw a line to a place on the map or an item
on the table. Messages shown while another is up wait their turn.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| text | text | the message |
| options | object, may be left out | settings in `{ }`, see below |

The options, all optional:

| Option | Kind | Does |
|---|---|---|
| `pause` | true/false | stop the mission clock while the message is up |
| `wait` | true/false | the script waits until the player presses OK |
| `at` | [Position](../objects/Position.md) | draw a line to this point on the map |
| `pointAt` | text | draw a line to an item on the table, e.g. `"%Radio"` |

Items for `pointAt`: `"%Map"`, `"%Radio"`, `"%Clock"`, `"%IntelDoc"`, `"%BriefingDoc"`,
`"%TranscriptDoc"`, `"%FieldManual"`, `"%Protractor"`, `"%PenBlack"`, `"%PenBlue"`,
`"%PenRed"`, `"%Eraser"`, `"%UnitCounterDrawer"`.

## Examples

### Example 1: a plain message

```
showDialog("Enemy armour has been sighted to the east.")
```

### Example 2: wait until read, with the clock stopped

```
showDialog("Your engineers can build a bridge here.", {pause: true, wait: true})
radio("Engineers, get to work.")
```

- `pause: true` stops the clock while the message is up.
- `wait: true` holds the script; the radio line comes only after OK.

### Example 3: point at the map

```
showDialog("The enemy holds this hill.", {at: pos(2400, 1650)})
```

- [pos()](../functions/pos.md) makes a map position, here 2400 m from the left and 1650 m from the top.

### Example 4: point at a table item

```
showDialog("Pick up the radio to give orders.", {pointAt: "%Radio", wait: true})
```

## Notes

- A Condition box cannot use `wait: true`: conditions must answer at once.
- The event [onDialogClosed](../events/onDialogClosed.md) runs when the player closes a message.

## Common mistakes

```wrong
showDialog("Read this", pause: true)   // options go inside { }
```

## See also

[radio()](../functions/radio.md), [onDialogClosed](../events/onDialogClosed.md), [A step-by-step tutorial](../recipes/tutorial_steps.md)
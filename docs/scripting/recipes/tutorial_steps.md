# A step-by-step tutorial

Show messages one after another, and wait for the player to do each step.

## In the mission script

```
function onMissionStart() {
    showDialog("Welcome to the command table, commander.", {wait: true, pause: true})
    showDialog("This is your map. Draw a route on it with a pen.", {wait: true, pointAt: "%Map"})
    while (drawingCount() == 0) {
        sleepReal(0.5)       // check twice a second, also while paused
    }
    showDialog("Good. Now pick up the radio and give your first order.", {wait: true, pointAt: "%Radio"})
}

function onRadio(text) {
    if (text.includes("move")) {
        radio("Roger, moving. You have the hang of it.")
    }
}
```

## How it works

- `{wait: true}` makes the script wait until the player closes each message.
- `{pause: true}` stops the mission clock while the message is up.
- The `while` loop waits until the player has drawn something. It uses [sleepReal()](../functions/sleepReal.md) so it
  keeps checking while the clock is stopped.
- `pointAt` draws a line from the message to an item on the table.

**Uses:** [showDialog()](../functions/showDialog.md), [drawingCount()](../functions/drawingCount.md), [sleepReal()](../functions/sleepReal.md), [onRadio](../events/onRadio.md).
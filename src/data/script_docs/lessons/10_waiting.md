# Waiting and timing

Missions are about timing. There are three ways to make something happen later.

## sleep: pause this script

[[sleep]] pauses the script it is in for some seconds of mission time, then goes on with the
next line. Other scripts keep running meanwhile.

```
radio("Artillery, fire for effect.")
sleep(45)
radio("Splash, over.")
```

[[sleepReal]] waits real seconds instead, which also pass while the game is paused (useful in
tutorials).

## Waiting for the player to read

[[showDialog]] shows a message box. With `{wait: true}` the script waits until the player
presses OK:

```
showDialog("Welcome, commander. Your units are on the table.", {wait: true})
showDialog("Click a unit counter to select it.", {wait: true})
```

## Timers: something later, without waiting

[[setTimer]] asks for a reminder. The script does not wait; when the time comes, the game
calls the event [[onTimer]] in the mission script with the timer's name:

```
// mission script
setTimer("first_wave", 300)

function onTimer(name) {
    if (name == "first_wave") {
        radio("Enemy armour spotted moving west!")
        setPosture("enemy", "attack")
    }
}
```

Give `true` as a third value to repeat the timer: `setTimer("check", 60, true)` goes off every
minute until [[clearTimer]] stops it.

## Which one should I use?

| You want | Use |
|---|---|
| a short pause between two lines | [[sleep]] |
| the player to read something first | [[showDialog]] with `{wait: true}` |
| something to happen at a set time, or again and again | [[setTimer]] and [[onTimer]] |
| a trigger to fire after some time | a Condition like `return time() > 600` |

**Next:** [[events]].

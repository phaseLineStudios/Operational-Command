# Report the first enemy contact

The first time any player unit spots the enemy, HQ reacts, but only once.

## In the mission script

```
let contact_reported = false

function onContactGained(observer, target) {
    if (contact_reported || !observer.playable) {
        return
    }
    contact_reported = true
    observer.say("Contact! Enemy " + target.title + " at " + target.grid + ".")
    sleep(4)
    radio("Roger, all units go to cover and hold.")
}
```

## How it works

`contact_reported` starts as `false`. The first contact sets it to `true`, so every later
call leaves the handler at once with `return`.

**Uses:** [onContactGained](../events/onContactGained.md), [Unit.say()](../methods/Unit.say.md), [radio()](../functions/radio.md).
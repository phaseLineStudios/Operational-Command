# Lists and loops

## Lists

A **list** holds several values in order, between square brackets:

```
let callsigns = ["ALPHA", "BRAVO", "CHARLIE"]
print(callsigns.length)     // 3: how many items
print(callsigns[0])         // "ALPHA": items are counted from 0
callsigns.push("DELTA")     // add one at the end
```

Many functions give back lists. [units()](../functions/units.md) gives a list of units, for example:

```
let enemies = units("enemy")
radio("Intel counts " + enemies.length + " enemy units.")
```

See [List](../objects/List.md) for everything a list can do.

## for ... of: once for every item

A **loop** repeats lines. `for (let x of list)` runs its block once for each item, with `x`
holding the item:

```
for (let u of units("player")) {
    u.say(u.callsign + " checking in.")
}
```

Every player unit says its callsign, one after another.

## Counting with for

The classic counting loop has three parts: a start, a condition to keep going, and a step:

```
for (let i = 1; i <= 3; i++) {
    radio("Countdown " + i)
}
```

`i` starts at 1, the loop runs while `i <= 3`, and `i++` adds one after each round. It says
*Countdown 1*, *Countdown 2*, *Countdown 3*.

## while: repeat as long as something holds

```
while (thisTrigger.countInside("enemy") > 0) {
    sleep(10)   // check again in 10 seconds
}
radio("The area is clear.")
```

> **Watch out:** a `while` loop that never waits and never ends freezes nothing, but the game
> stops it after a while with *"an endless loop?"*. Put a [sleep()](../functions/sleep.md) in loops that wait for
> something to happen.

## Leaving a loop early

`break` leaves the loop at once; `continue` skips to the next round:

```
for (let u of units("player")) {
    if (u.isDestroyed) {
        continue            // skip lost units
    }
    if (u.strength < 5) {
        radio(u.callsign + " needs help!")
        break               // one call for help is enough
    }
}
```

## Objects you make yourself

Curly brackets with names make your own object, handy to keep related values together:

```
let score = {kills: 0, losses: 0}
score.kills += 1
radio("Kills so far: " + score.kills)
```

**Next:** [Waiting and timing](../lessons/10_waiting.md).
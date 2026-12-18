# Functions

A **function** is a named instruction. You have already used many: [radio()](../functions/radio.md), [sleep()](../functions/sleep.md),
[time()](../functions/time.md). This lesson shows how they work, and how to make your own.

## Giving a function what it needs

The values in the brackets are the function's **arguments**. Some functions need none, some
need several, separated by commas:

```
endMission()                                  // needs nothing
radio("Contact!")                              // needs one: the text
setTimer("reinforcements", 300)                // needs two: a name and seconds
```

Each function's page lists what it needs under **How to write it**. A `?` after a name means
you may leave that one out: `units(side?)` can be written `units()` or `units("enemy")`.

## Getting an answer back

Many functions **give back** a value. You can store it, compare it, or pass it on:

```
let now = time()                  // store the answer
if (time() > 600) { }             // compare it
radio("Mission time: " + time())  // use it in a message
```

The **Gives back** line on a function's page says what you get.

## Making your own function

When you need the same few lines in several places, put them in a function. Write it in the
[The mission script](../lessons/06_mission_script.md):

```
function reportStrength(callsign) {
    let u = unit(callsign)
    radio(callsign + " reports " + u.strength + " men left.")
}
```

- `function` says *a new function starts here*.
- `reportStrength` is its name.
- `(callsign)` is what it needs. Inside, `callsign` is a variable holding what the caller gave.
- The lines in `{ }` run each time the function is called.

Now any script can call it: `reportStrength("ALPHA")`.

## Giving an answer back

`return` ends the function and gives a value back to whoever called it:

```
function isBadlyHurt(callsign) {
    return unit(callsign).strength < 10
}
```

A trigger condition can then be `return isBadlyHurt("ALPHA")`.

## Values you may leave out

Give a parameter a value with `=` to make it optional:

```
function warn(text, times = 1) {
    for (let i = 0; i < times; i++) {
        radio(text)
    }
}
```

`warn("Gas! Gas! Gas!")` says it once, `warn("Gas! Gas! Gas!", 3)` three times.

> **Tip:** write your functions at the top level of a script, never inside an `if` or inside
> another function.

**Next:** [Units, objectives and triggers: objects](../lessons/08_objects.md).
# Making decisions: if and else

`if` runs some lines only when a condition is true:

```
if (unit("ALPHA").strength < 10) {
    radio("Alpha, pull back, you are taking too many losses.")
}
```

Read it as: *if Alpha's strength is below 10, then do what is between the curly brackets
`{ }`.* The condition goes in round brackets `( )`, the lines to run in curly brackets.

## else: otherwise

```
if (bridgesBuilt() > 0) {
    radio("The bridge is up. Cross now.")
} else {
    radio("Engineers, where is my bridge?")
}
```

`else` runs when the condition is false. Exactly one of the two radio calls happens.

## More than two choices

```
let alpha = unit("ALPHA")
if (alpha.morale == "broken") {
    radio("Alpha has broken. Fall back!")
} else if (alpha.morale == "shaken") {
    radio("Alpha, steady. Help is coming.")
} else {
    radio("Alpha, keep pushing.")
}
```

The game checks the conditions from the top and runs the first block whose condition is
true. The last `else` runs if none was.

## Blocks can hold anything

Inside `{ }` you can write as many lines as you like, even another `if`:

```
if (time() > 900) {
    radio("Fifteen minutes. Time is running out.")
    if (thisTrigger.countInside("enemy") > 0) {
        radio("And the enemy still holds the town!")
    }
}
```

> **Tip:** indent the lines inside a block (press Tab). The game does not need it, but it
> makes it easy to see which lines belong to which `if`.

**Next:** [The mission script](../lessons/06_mission_script.md).
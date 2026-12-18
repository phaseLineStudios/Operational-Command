# Values and variables

Scripts work with **values**. There are only a few kinds:

| Kind | Looks like | Used for |
|---|---|---|
| number | `12`, `3.5`, `-200` | times, distances, counts |
| text | `"ALPHA"`, `'hello'` | names, messages |
| true/false | `true`, `false` | yes-or-no answers |
| nothing | `null` | "there is no such thing" |

There are also lists (`["ALPHA", "BRAVO"]`) and objects (`{kills: 0}`); they get their own
lesson, [Lists and loops](../lessons/09_lists_and_loops.md).

## Variables: values with a name

A **variable** is a box with a name that holds a value. You make one with `let`:

```
let reinforcements = 4
let message = "Hold your position."
radio(message)
```

The first line makes a box called `reinforcements` and puts `4` in it. Later lines can use the
name instead of the value: `radio(message)` says *"Hold your position."*

You can put a new value in the box at any time, without `let` (the box already exists):

```
let reinforcements = 4
reinforcements = reinforcements - 1   // now 3
reinforcements += 2                    // a shorter way to add: now 5
reinforcements++                       // add one: now 6
```

## const: a value that never changes

Use `const` instead of `let` for values you want to set once and never change. The editor
stops you if a line tries to change one:

```
const ENEMY_ARRIVES_AFTER = 600   // seconds
```

> **Tip:** names may use letters, digits and `_`, but cannot start with a digit. They are
> case-sensitive: `count` and `Count` are two different names.

## Calculating

| Sign | Means | Example | Gives |
|---|---|---|---|
| `+` | add (or join text) | `2 + 3`, `"Hello " + "there"` | `5`, `"Hello there"` |
| `-` | subtract | `10 - 4` | `6` |
| `*` | multiply | `3 * 4` | `12` |
| `/` | divide | `7 / 2` | `3.5` |
| `%` | remainder after dividing | `7 % 2` | `1` |

Joining text with numbers is handy for messages:

```
let left = 3
radio("Only " + left + " vehicles left!")   // says "Only 3 vehicles left!"
```

## Seeing what is in a variable

[print()](../functions/print.md) writes values to the game log (open it with F3 while testing). Use it to check
what your script is doing:

```
let start = time()
print("the script started at", start)
```

**Next:** [Conditions: asking yes-or-no questions](../lessons/04_conditions.md).
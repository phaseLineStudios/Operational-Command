# When something is wrong

Everyone makes mistakes when writing scripts. The game helps you find them.

## Mistakes found while you type

The script box checks your script as you type. A line with a mistake turns **red**, and the
message under the box tells you the line number and what is wrong. Hover the red line to read
it again. A script with a mistake does not run at all in the mission, so fix every red line.

| The message says | It usually means |
|---|---|
| `unknown name 'x'` | a typo, or a variable you never made with `let` |
| `unknown function 'x'` | a typo in a function's name (names are case-sensitive) |
| `x takes 1 argument(s), not 2` | too many or too few values in the brackets |
| `expected ), found ...` | a bracket is missing or one too many |
| `{ not closed` | a `{` has no matching `}` |
| `text not closed` | a quote mark `"` is missing |
| `there is no objective "x" in the briefing` | the objective's id is spelled differently |
| `'x' is a const and cannot change` | you tried to change a `const` |

## Mistakes found while playing

Some mistakes only show when the mission runs, for example using a unit that does not exist.
The script then stops at that line, and the game log (F3 while testing) shows a message like:

```syntax
trigger ambush on activate: line 2: cannot read .strength of null (it does not exist)
```

It names the trigger and box, the line, and the problem. Common ones:

| Message | Fix |
|---|---|
| `cannot read .x of null` | the thing does not exist: check for `null` first (see [Units, objectives and triggers: objects](../lessons/08_objects.md)) |
| `cannot use - on text and number` | a text where a number was needed: see [Number()](../functions/Number.md) |
| `ran 200000 steps without a pause` | a loop that never ends: add a [sleep()](../functions/sleep.md) in it |
| `a condition cannot wait` | a [sleep()](../functions/sleep.md) or waiting dialog inside a Condition box |

## Finding out what happens

Use [print()](../functions/print.md) to write values to the log while testing:

```
print("alpha strength:", unit("ALPHA").strength, "time:", time())
```

## The classic mistakes

```wrong
if (time() = 600) { }        // one = puts a value; comparing needs ==
```

```wrong
radio(Hold position)         // text needs quote marks: "Hold position"
```

```wrong
Radio("Hold position")       // names are case-sensitive: radio, not Radio
```

**Next:** [Cheat sheet](../lessons/13_cheat_sheet.md).
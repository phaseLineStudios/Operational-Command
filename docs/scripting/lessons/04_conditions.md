# Conditions: asking yes-or-no questions

Many things in a script depend on a question: *has ten minutes passed? is Alpha still alive?
are there enemies in the town?* The answer is always `true` or `false`.

## Comparing

| Sign | Asks | Example |
|---|---|---|
| `==` | is it the same? | `unit("ALPHA").morale == "broken"` |
| `!=` | is it different? | `missionState() != "running"` |
| `<` | is it less? | `time() < 300` |
| `>` | is it more? | `unit("ALPHA").strength > 10` |
| `<=` | less or the same? | `time() <= 60` |
| `>=` | more or the same? | `bridgesBuilt() >= 1` |

> **Watch out:** one `=` *puts a value in a variable*. Two, `==`, *compares*. Writing `=` where
> you meant `==` is the most common mistake there is.

## Combining questions

| Write | Means | True when |
|---|---|---|
| `a && b` | a **and** b | both are true |
| `a \|\| b` | a **or** b | at least one is true |
| `!a` | **not** a | a is false |

```
// after 5 minutes, and only while the clock runs
return time() > 300 && isRunning()
```

## The Condition box

A trigger's **Condition** box answers the question *"may this trigger fire now?"*. The game
asks it about five times a second. Your script answers with `return`:

```
return time() > 600   // fire once ten minutes have passed
```

`return` gives the answer back. If the answer is `true` (and the trigger's area test, **Fires
when**, also holds), the trigger fires.

An empty Condition box counts as `true`: the trigger then only looks at its area.

Some more conditions:

```
// fire when no enemy is left inside this trigger's area
return thisTrigger.countInside("enemy") == 0
```

```
// fire when Alpha has lost more than half of its 30 men
return unit("ALPHA").strength < 15
```

> **Tip:** a condition must answer at once. It cannot wait: [sleep()](../functions/sleep.md) and dialogs with
> `{wait: true}` are not allowed in a Condition box.

**Next:** [Making decisions: if and else](../lessons/05_if_else.md).
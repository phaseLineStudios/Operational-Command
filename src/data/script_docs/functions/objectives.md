## What it does

Gives back a [[List]] of every briefing objective, each an [[Objective]].

## Examples

### Example 1: how many are done?

```
let done = 0
for (let o of objectives()) {
    if (o.state == "completed") {
        done++
    }
}
radio(done + " of " + objectives().length + " objectives completed.")
```

- `for (let o of objectives())` runs the block once per objective, with `o` being it.
- `done++` counts the completed ones.

### Example 2: fail everything still open

```
for (let o of objectives()) {
    if (o.state == "pending") {
        o.fail()
    }
}
```

## See also

[[objective]], [[Objective]], [[lists_and_loops]]

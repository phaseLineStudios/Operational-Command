# objectives()

*Mission*

Every briefing objective.

## How to write it

```syntax
objectives()
```

**Gives back:** list of [Objective](../objects/Objective.md)

## What it does

Gives back a [List](../objects/List.md) of every briefing objective, each an [Objective](../objects/Objective.md).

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

[objective()](../functions/objective.md), [Objective](../objects/Objective.md), [Lists and loops](../lessons/09_lists_and_loops.md)
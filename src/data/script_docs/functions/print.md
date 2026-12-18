## What it does

Writes values to the game log, one line, with spaces between them. Players never see it; it is
for you, to find out what your script is doing while you test. Open the log with **F3**
(Log tab) during a play test.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| value... | anything, as many as you like | what to write |

## Examples

### Example 1: what is happening?

```
print("enemy units:", units("enemy").length, "time:", time())
```

writes something like `enemy units: 7 time: 312.6`.

### Example 2: check a function is reached

```
function onUnitDestroyed(unit) {
    print("destroyed:", unit.callsign, unit.side)
}
```

## See also

[[mistakes]], [[String]]

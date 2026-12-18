## What it does

Tells whether the radio net is jammed now (see [[jamRadio]]).

## Examples

### Example 1: wait for the jamming to clear

```
while (isJammed()) {
    sleepReal(1)
}
radio("Net is clear, send your traffic.")
```

## See also

[[jamRadio]], [[radio]]

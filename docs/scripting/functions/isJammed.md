# isJammed()

*Radio and dialogs*

True while the radio net is jammed.

## How to write it

```syntax
isJammed()
```

**Gives back:** true/false

## What it does

Tells whether the radio net is jammed now (see [jamRadio()](../functions/jamRadio.md)).

## Examples

### Example 1: wait for the jamming to clear

```
while (isJammed()) {
    sleepReal(1)
}
radio("Net is clear, send your traffic.")
```

## See also

[jamRadio()](../functions/jamRadio.md), [radio()](../functions/radio.md)
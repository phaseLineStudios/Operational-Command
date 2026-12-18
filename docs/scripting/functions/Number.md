# Number()

*Language*

The text as a number ("12.5" -> 12.5); 0 if not.

## How to write it

```syntax
Number(value)
```

**Gives back:** number

## What it does

Turns text into a number: `"12.5"` becomes `12.5`. Text that is not a number gives `0`.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| value | text or number | the text to read as a number |

## Examples

### Example 1: a number in a radio call

```
function onRadio(text) {
    let words = text.split(" ")
    if (words[0] == "delay") {
        let minutes = Number(words[1])
        setTimer("go", minutes * 60)
        radio("Roger, waiting " + minutes + " minutes.")
    }
}
```

- `text.split(" ")` cuts *"delay 5"* into the list `["delay", "5"]`.
- `Number(words[1])` turns `"5"` into the number `5`, so it can be multiplied.

## See also

[String()](../functions/String.md), [Text.split()](../methods/Text.split.md)
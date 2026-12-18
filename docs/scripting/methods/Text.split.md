# Text.split()

*[Text](../objects/Text.md) method*

The pieces between the separators.

## How to write it

```syntax
text.split(separator)
```

**Gives back:** list

## What it does

Cuts the text into a [List](../objects/List.md) of pieces wherever the separator is.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| separator | text | where to cut, e.g. `" "` for words |

## Examples

### Example 1: the words of a radio call

```
function onRadio(text) {
    let words = text.split(" ")
    radio("You said " + words.length + " words.")
}
```

## See also

[List.join()](../methods/List.join.md), [Number()](../functions/Number.md)
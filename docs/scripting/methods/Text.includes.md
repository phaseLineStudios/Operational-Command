# Text.includes()

*[Text](../objects/Text.md) method*

True if the text holds the part.

## How to write it

```syntax
text.includes(part)
```

**Gives back:** true/false

## What it does

Gives back `true` if the text contains the part anywhere.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| part | text | what to look for |

## Examples

### Example 1: a word in a radio call

```
function onRadio(text) {
    if (text.includes("medic")) {
        radio("Medevac is on its way.")
    }
}
```

- What the player said is in small letters, so look for small letters.

## See also

[Text.startsWith()](../methods/Text.startsWith.md), [Text.indexOf()](../methods/Text.indexOf.md), [onRadio](../events/onRadio.md)
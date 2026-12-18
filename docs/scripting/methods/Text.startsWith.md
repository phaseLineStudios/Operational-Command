# Text.startsWith()

*[Text](../objects/Text.md) method*

True if the text starts with the part.

## How to write it

```syntax
text.startsWith(part)
```

**Gives back:** true/false

## What it does

Gives back `true` if the text begins with the part.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| part | text | what it should begin with |

## Examples

### Example 1

```
function onRadio(text) {
    if (text.startsWith("hq")) {
        radio("HQ here, go ahead.")
    }
}
```

## See also

[Text.endsWith()](../methods/Text.endsWith.md), [Text.includes()](../methods/Text.includes.md)
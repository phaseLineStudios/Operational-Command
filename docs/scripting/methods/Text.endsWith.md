# Text.endsWith()

*[Text](../objects/Text.md) method*

True if the text ends with the part.

## How to write it

```syntax
text.endsWith(part)
```

**Gives back:** true/false

## What it does

Gives back `true` if the text ends with the part.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| part | text | what it should end with |

## Examples

### Example 1

```
function onRadio(text) {
    if (text.endsWith("over")) {
        radio("Roger, out.")
    }
}
```

## See also

[Text.startsWith()](../methods/Text.startsWith.md)
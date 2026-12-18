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

[[Text.startsWith]], [[Text.indexOf]], [[onRadio]]

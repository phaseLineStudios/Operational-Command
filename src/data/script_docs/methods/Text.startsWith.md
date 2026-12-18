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

[[Text.endsWith]], [[Text.includes]]

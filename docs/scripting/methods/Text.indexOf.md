# Text.indexOf()

*[Text](../objects/Text.md) method*

Where the part starts, -1 if it is not there.

## How to write it

```syntax
text.indexOf(part)
```

**Gives back:** number

## What it does

Gives back where the part starts in the text (the first letter is 0), or `-1` if it is not there.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| part | text | what to look for |

## Examples

### Example 1

```
let said = "move to grid 452 318"
let at = said.indexOf("grid")   // 8
let grid = said.slice(at + 5)    // "452 318"
```

## See also

[Text.includes()](../methods/Text.includes.md), [Text.slice()](../methods/Text.slice.md)
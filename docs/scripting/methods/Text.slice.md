# Text.slice()

*[Text](../objects/Text.md) method*

The letters from start up to (not with) end.

## How to write it

```syntax
text.slice(start, end?)
```

**Gives back:** text

## What it does

Gives back part of the text: the letters from `start` up to, but not including, `end`.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| start | number | where to start (0 is the first letter) |
| end | number, may be left out | where to stop; the end of the text if left out |

## Examples

### Example 1

```
let code = "ALPHA-2"
let base = code.slice(0, 5)   // "ALPHA"
```

## See also

[Text.indexOf()](../methods/Text.indexOf.md), [Text.split()](../methods/Text.split.md)
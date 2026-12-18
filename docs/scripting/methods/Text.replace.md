# Text.replace()

*[Text](../objects/Text.md) method*

The text with every part replaced.

## How to write it

```syntax
text.replace(part, with)
```

**Gives back:** text

## What it does

Gives back the text with every place the part appears replaced by other text.

## Parameters

| Name | Kind | What to put there |
|---|---|---|
| part | text | what to replace |
| with | text | what to put in its place |

## Examples

### Example 1

```
let template = "NAME, report your position."
radio(template.replace("NAME", "Bravo"))
```

## See also

[Text](../objects/Text.md)
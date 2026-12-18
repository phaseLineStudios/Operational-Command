# Text.toLowerCase()

*[Text](../objects/Text.md) method*

The text in small letters.

## How to write it

```syntax
text.toLowerCase()
```

**Gives back:** text

## What it does

Gives back the text in small letters. Useful for comparing texts without caring about capitals.

## Examples

### Example 1: compare without capitals

```
let answer = "YES"
if (answer.toLowerCase() == "yes") {
    radio("Confirmed.")
}
```

## See also

[Text.toUpperCase()](../methods/Text.toUpperCase.md)
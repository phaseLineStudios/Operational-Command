# Text

*Object*

Any text value, like `"ALPHA"` or what the player said on the radio. Write text between
double `"..."` or single `'...'` quote marks. `+` joins texts.

```
let said = "Request smoke at grid 452 318"
if (said.toLowerCase().includes("smoke")) {
    radio("Smoke on the way.")
}
print(said.length)        // how many letters
print(said[0])            // "R": the first letter
```

Text methods never change the text itself; they give back a new text.

## Fields

| Field | Kind | What it is |
|---|---|---|
| `length` | number | How many letters. |

## Methods

- [Text.toUpperCase()](../methods/Text.toUpperCase.md): The text in capitals.
- [Text.toLowerCase()](../methods/Text.toLowerCase.md): The text in small letters.
- [Text.includes()](../methods/Text.includes.md): True if the text holds the part.
- [Text.startsWith()](../methods/Text.startsWith.md): True if the text starts with the part.
- [Text.endsWith()](../methods/Text.endsWith.md): True if the text ends with the part.
- [Text.indexOf()](../methods/Text.indexOf.md): Where the part starts, -1 if it is not there.
- [Text.slice()](../methods/Text.slice.md): The letters from start up to (not with) end.
- [Text.split()](../methods/Text.split.md): The pieces between the separators.
- [Text.trim()](../methods/Text.trim.md): The text without spaces at either end.
- [Text.replace()](../methods/Text.replace.md): The text with every part replaced.

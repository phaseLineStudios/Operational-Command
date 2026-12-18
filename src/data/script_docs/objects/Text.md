# Text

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

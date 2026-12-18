# React to something the player says

Answer when the player asks for something on the radio.

## In the mission script

```
function onRadio(text) {
    if (text.includes("request smoke")) {
        radio("Roger, smoke on the way.")
    } else if (text.includes("sitrep")) {
        radio("HQ: " + units("enemy").length + " enemy units reported in the area.")
    }
}
```

## Notes

- The text is in small letters, so compare with small letters too.
- For a fixed phrase that should fire a trigger, the scenario's **Custom Commands**
  (Attributes ▸ Custom Commands) are simpler: they link a phrase to a trigger without any
  script.

**Uses:** [onRadio](../events/onRadio.md), [Text.includes()](../methods/Text.includes.md), [units()](../functions/units.md).
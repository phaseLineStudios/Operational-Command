# onRadio

*Event, written in the [mission script](../lessons/06_mission_script.md)*

The player sent a radio message (in small letters).

## How to write it

```syntax
function onRadio(text) {
    // what to do
}
```

## When it happens

Every time the player says something on the radio (spoken or typed).

## What you get

| Value | Kind | What it is |
|---|---|---|
| text | text | what the player said, in small letters |

## Examples

### Example 1

```
function onRadio(text) {
    if (text.includes("sitrep")) {
        radio("HQ: all quiet on the northern flank.")
    }
}
```

## Notes

- Write the function at the top level of the [mission script](../lessons/06_mission_script.md). See [Reacting to the game: events](../lessons/11_events.md).

## See also

[React to something the player says](../recipes/radio_keyword.md), [lastRadio()](../functions/lastRadio.md), [Text.includes()](../methods/Text.includes.md)
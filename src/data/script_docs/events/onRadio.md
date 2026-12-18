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

- Write the function at the top level of the [[mission_script|mission script]]. See [[events]].

## See also

[[radio_keyword]], [[lastRadio]], [[Text.includes]]

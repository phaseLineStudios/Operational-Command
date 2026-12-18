# lastRadio()

*Radio and dialogs*

The player's last transmission in small letters; "" once every trigger has seen it.

## How to write it

```syntax
lastRadio()
```

**Gives back:** text

## What it does

Gives back the player's last radio transmission, in small letters. Every trigger's Condition
gets one look at it right after the player speaks; after that it is empty text `""` again.

## Examples

### Example 1: a trigger that fires on a phrase

```
// Condition
return lastRadio().includes("ready to cross")
```

- [Text.includes()](../methods/Text.includes.md) asks *does the text contain this part?*
- The trigger fires right after the player says something with *ready to cross* in it.

## Notes

- Use small letters in what you look for: the text is always in small letters.
- In the mission script, the event [onRadio](../events/onRadio.md) is simpler: it gets the text every time.
- The scenario's **Custom Commands** link a fixed phrase to a trigger without any script.

## See also

[onRadio](../events/onRadio.md), [Text.includes()](../methods/Text.includes.md)
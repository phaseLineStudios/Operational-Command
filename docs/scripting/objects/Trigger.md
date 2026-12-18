# Trigger

*Object*

A trigger from the scenario: an area on the map with a condition and scripts. You get one
from [trigger()](../functions/trigger.md) (by its id), from `thisTrigger` inside its own boxes (see [thisTrigger](../functions/thisTrigger.md)),
and from the events [onTriggerActivated](../events/onTriggerActivated.md) and [onTriggerDeactivated](../events/onTriggerDeactivated.md).

It is mostly used to ask what is inside its area:

```
// Condition: three or more enemy units inside this trigger's area
return thisTrigger.countInside("enemy") >= 3
```

The side words used by its methods are `"friend"`, `"enemy"`, `"player"` and `"any"`.

## Fields

| Field | Kind | What it is |
|---|---|---|
| `id` | text | The trigger's id. |
| `title` | text | Its title. |
| `isActive` | true/false | True while it is active. |
| `center` | [Position](../objects/Position.md) | The middle of its area. |
| `size` | [Position](../objects/Position.md) | Its area's width and height (a circle's diameter is the larger). |
| `shape` | text | "rect" or "circle". |

## Methods

- [Trigger.unitsInside()](../methods/Trigger.unitsInside.md): Units of a side ("any" by default) in its area.
- [Trigger.countInside()](../methods/Trigger.countInside.md): How many units of a side are in its area.
- [Trigger.contains()](../methods/Trigger.contains.md): True if the unit or position is in its area.
- [Trigger.activate()](../methods/Trigger.activate.md): Activate it now, whatever its condition (once, if it runs once).

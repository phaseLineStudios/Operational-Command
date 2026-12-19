# Unit

*Object*

A unit on the map: a platoon, a tank section, a supply truck. You get one from [unit()](../functions/unit.md),
[units()](../functions/units.md), [unitsInArea()](../functions/unitsInArea.md), [Trigger.unitsInside()](../methods/Trigger.unitsInside.md) or from events such as
[onUnitDestroyed](../events/onUnitDestroyed.md).

Read its **fields** to learn about it, and call its **methods** to make it do something:

```
let alpha = unit("ALPHA")
if (alpha.strength < 10 && !alpha.isDestroyed) {
    alpha.say("Alpha here, we are down to " + alpha.strength + " men.")
}
```

Fields are read with a dot and no brackets (`alpha.strength`); methods have brackets
(`alpha.say("...")`).

## Fields

| Field | Kind | What it is |
|---|---|---|
| `id` | text | The unit's id in the scenario. |
| `callsign` | text | Its callsign, e.g. "ALPHA". |
| `title` | text | What kind of unit it is, e.g. "Rifle Platoon". |
| `side` | text | "friend" or "enemy". |
| `playable` | true/false | True for the player's own units. |
| `role` | text | Its deployment role, e.g. "RECON". |
| `position` | [Position](../objects/Position.md) | Where it is. |
| `grid` | text | Its 6-digit grid reference. |
| `strength` | number | Soldiers left: crews and men on foot. |
| `vehicles` | number | Vehicles it started with, wrecks included. |
| `vehiclesLeft` | number | Vehicles still working with a crew. |
| `onFoot` | true/false | True while some of its troops are out of their vehicles. |
| `isDestroyed` | true/false | True once it is destroyed, has surrendered or is out of the exercise (MILES). |
| `inCombat` | true/false | True while it sees an enemy. |
| `morale` | text | "steady", "shaken" or "broken". |
| `fuel` | number | Fuel left, in percent. |
| `miles` | true/false | True while it uses MILES exercise gear and fires blanks. |
| `milesOut` | true/false | True once MILES hits put it out of the exercise. |

## Methods

- [Unit.gridRef()](../methods/Unit.gridRef.md): Its grid reference with 6, 8 or 10 digits.
- [Unit.say()](../methods/Unit.say.md): The unit says the text on the radio, in its own voice.
- [Unit.setFuel()](../methods/Unit.setFuel.md): Set its fuel, 0 to 100.
- [Unit.setAmmo()](../methods/Unit.setAmmo.md): Set every kind of ammunition it carries, 0 to 100.
- [Unit.resetMiles()](../methods/Unit.resetMiles.md): The umpire puts it back in the exercise: its MILES hits are cleared.
- [Unit.removeMiles()](../methods/Unit.removeMiles.md): Take off its MILES gear: from now on it fires live rounds.
- [Unit.withdraw()](../methods/Unit.withdraw.md): Take it off the map: it leaves the mission (an exercise enemy sent home).
- [Unit.dismount()](../methods/Unit.dismount.md): Its troops get out and stay on foot until mountUp().
- [Unit.mountUp()](../methods/Unit.mountUp.md): Its troops get in where there is room, until it next moves.
- [Unit.distanceTo()](../methods/Unit.distanceTo.md): Metres to another unit or a position.
- [Unit.giveToCommander()](../methods/Unit.giveToCommander.md): Hand it to its side's commander now; its remaining tasks are dropped.
- [Unit.takeFromCommander()](../methods/Unit.takeFromCommander.md): Take it from its side's commander; it holds where it is.

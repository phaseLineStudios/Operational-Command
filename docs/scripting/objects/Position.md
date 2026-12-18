# Position

*Object*

A point on the map, in metres: `x` from the map's left edge, `y` from its top edge. Make one
with [pos()](../functions/pos.md); units, triggers and fire missions give them too (`unit("ALPHA").position`,
`thisTrigger.center`).

```
let here = unit("ALPHA").position
let bridge = pos(2400, 1800)
print("Alpha is", here.distanceTo(bridge), "metres from the bridge")
```

Two positions can be added or subtracted: `pos(100, 0) + pos(0, 50)` is `pos(100, 50)`.

## Fields

| Field | Kind | What it is |
|---|---|---|
| `x` | number | Metres east from the map's left edge. |
| `y` | number | Metres south from the map's top edge. |

## Methods

- [Position.distanceTo()](../methods/Position.distanceTo.md): Metres to the other position.

# Position

A point on the map, in metres: `x` from the map's left edge, `y` from its top edge. Make one
with [[pos]]; units, triggers and fire missions give them too (`unit("ALPHA").position`,
`thisTrigger.center`).

```
let here = unit("ALPHA").position
let bridge = pos(2400, 1800)
print("Alpha is", here.distanceTo(bridge), "metres from the bridge")
```

Two positions can be added or subtracted: `pos(100, 0) + pos(0, 50)` is `pos(100, 50)`.

# Unit

A unit on the map: a platoon, a tank section, a supply truck. You get one from [[unit]],
[[units]], [[unitsInArea]], [[Trigger.unitsInside]] or from events such as
[[onUnitDestroyed]].

Read its **fields** to learn about it, and call its **methods** to make it do something:

```
let alpha = unit("ALPHA")
if (alpha.strength < 10 && !alpha.isDestroyed) {
    alpha.say("Alpha here, we are down to " + alpha.strength + " men.")
}
```

Fields are read with a dot and no brackets (`alpha.strength`); methods have brackets
(`alpha.say("...")`).

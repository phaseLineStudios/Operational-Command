# List

A list holds values in order. Write one with square brackets; many functions give lists
back, like [[units]] and [[objectives]].

```
let squad = ["ALPHA", "BRAVO"]
squad.push("CHARLIE")        // add at the end
print(squad.length)           // 3
print(squad[0])               // "ALPHA": counting starts at 0
squad[1] = "DELTA"            // replace the second item
for (let callsign of squad) {
    print(callsign)
}
```

Asking for an item that is not there (`squad[10]`) gives `null`. See [[lists_and_loops]] for
the basics.

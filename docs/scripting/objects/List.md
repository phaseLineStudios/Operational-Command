# List

*Object*

A list holds values in order. Write one with square brackets; many functions give lists
back, like [units()](../functions/units.md) and [objectives()](../functions/objectives.md).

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

Asking for an item that is not there (`squad[10]`) gives `null`. See [Lists and loops](../lessons/09_lists_and_loops.md) for
the basics.

## Fields

| Field | Kind | What it is |
|---|---|---|
| `length` | number | How many items. |

## Methods

- [List.push()](../methods/List.push.md): Add items at the end.
- [List.pop()](../methods/List.pop.md): Take the last item off.
- [List.shift()](../methods/List.shift.md): Take the first item off.
- [List.unshift()](../methods/List.unshift.md): Add an item at the start.
- [List.includes()](../methods/List.includes.md): True if the list holds the item.
- [List.indexOf()](../methods/List.indexOf.md): Where the item is, -1 if it is not there.
- [List.slice()](../methods/List.slice.md): A copy of the items from start up to (not with) end.
- [List.splice()](../methods/List.splice.md): Take count items (all to the end) out from start.
- [List.join()](../methods/List.join.md): The items as one text, "," between them by default.
- [List.reverse()](../methods/List.reverse.md): Turn the list around, in place.
- [List.sort()](../methods/List.sort.md): Sort numbers or texts, in place.
- [List.concat()](../methods/List.concat.md): A new list: this one, then the other.

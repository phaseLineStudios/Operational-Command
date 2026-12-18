# Object

*Object*

Objects you make yourself with curly brackets hold named values:

```
let score = {kills: 0, losses: 0}
score.kills += 1                  // change a value
score["losses"] = 2               // the same, with the name as text
print("kills" in score)           // true: it has that name
```

`Object` has two functions that tell you what is inside one: [Object.keys()](../methods/Object.keys.md) and
[Object.values()](../methods/Object.values.md). `for (let name in score)` runs once for every name.

## Methods

- [Object.keys()](../methods/Object.keys.md): The object's keys.
- [Object.values()](../methods/Object.values.md): The object's values.

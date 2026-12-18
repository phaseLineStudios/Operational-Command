## What it does

Inside a trigger's three boxes, `thisTrigger` is that trigger itself, as a [[Trigger]]. It is
not a function: write it without brackets.

## Examples

### Example 1: a Condition about this trigger's area

```
return thisTrigger.countInside("enemy") == 0
```

### Example 2: name the trigger in a message

```
radio("Phase line " + thisTrigger.title + " reached.")
```

### Example 3: point a message at the area

```
showDialog("Hold this area.", {at: thisTrigger.center})
```

## Notes

- It exists only in trigger boxes. In the mission script use [[trigger]] with an id.
- In a function in the mission script that a trigger box calls, it does not exist either:
  pass the trigger in as a value, e.g. `report(thisTrigger)`.

## Common mistakes

```wrong
thisTrigger().countInside("enemy")   // no brackets after thisTrigger
```

## See also

[[Trigger]], [[trigger]]

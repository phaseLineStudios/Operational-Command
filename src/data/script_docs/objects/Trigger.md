# Trigger

A trigger from the scenario: an area on the map with a condition and scripts. You get one
from [[trigger]] (by its id), from `thisTrigger` inside its own boxes (see [[thisTrigger]]),
and from the events [[onTriggerActivated]] and [[onTriggerDeactivated]].

It is mostly used to ask what is inside its area:

```
// Condition: three or more enemy units inside this trigger's area
return thisTrigger.countInside("enemy") >= 3
```

The side words used by its methods are `"friend"`, `"enemy"`, `"player"` and `"any"`.

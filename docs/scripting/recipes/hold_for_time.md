# Hold an area for some time

The objective is done once the player has held the town for ten minutes without a break.

## Set up

1. Give the briefing an objective with the id `hold_town`.
2. Place a trigger over the town. **Fires when**: *Player Inside*. **After (s)**: `600`.
   **Only once**: ticked.
3. **Condition** (no enemy may be in the town either):

```
return thisTrigger.countInside("enemy") == 0
```

4. **When it fires**:

```
objective("hold_town").complete()
radio("Town secured. Well done.")
```

## How it works

**After (s)** makes the trigger wait until both its area test and its Condition have been
true for 600 seconds in a row. If the enemy gets back into the town, or the player leaves, the
count starts again from zero.

**Uses:** [Trigger.countInside()](../methods/Trigger.countInside.md), [Objective.complete()](../methods/Objective.complete.md).
# Win when the enemy is driven out

The mission ends in victory once the player's units are in the town and no enemy is left
there.

## Set up

1. A briefing objective with the id `hold_town`.
2. A trigger over the town, **Fires when**: *None*, **Only once**: ticked.
3. **Condition**:

```
return thisTrigger.countInside("player") > 0 && thisTrigger.countInside("enemy") == 0
```

4. **When it fires**:

```
objective("hold_town").complete()
radio("The town is ours. All units, consolidate.")
sleep(10)
endMission()
```

## Notes

- You do not always need [endMission()](../functions/endMission.md): once every objective is completed or failed, the
  mission ends by itself after a short moment.
- `countInside("enemy")` only counts units that are still fighting; destroyed and surrendered
  units do not count.

**Uses:** [Trigger.countInside()](../methods/Trigger.countInside.md), [Objective.complete()](../methods/Objective.complete.md), [endMission()](../functions/endMission.md).
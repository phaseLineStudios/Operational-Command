# Enemy reinforcements after a while

After fifteen minutes the enemy commander goes over to the attack and heads for the town.

## In the mission script

```
setTimer("enemy_attack", 15 * 60)   // 15 minutes, in seconds

function onTimer(name) {
    if (name == "enemy_attack") {
        radio("All units: enemy armour moving west towards the town!")
        setPosture("enemy", "attack")
        addCommanderArea("enemy", "take", trigger("town").center, 300, "Town")
    }
}
```

## Hand units to the commander

Units you placed with tasks only follow their tasks. To let the enemy commander use them in
the attack too, hand them over at the same time:

```
function onTimer(name) {
    if (name == "enemy_attack") {
        unit("BORIS").giveToCommander()
        unit("IVAN").giveToCommander()
        setPosture("enemy", "attack")
    }
}
```

**Uses:** [setTimer()](../functions/setTimer.md), [onTimer](../events/onTimer.md), [setPosture()](../functions/setPosture.md), [addCommanderArea()](../functions/addCommanderArea.md),
[Unit.giveToCommander()](../methods/Unit.giveToCommander.md).
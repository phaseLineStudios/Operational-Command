# Your first trigger

Let us make HQ call the player when one of their units reaches a crossroads.

## Step by step

1. Open your scenario in the scenario editor.
2. Place a **trigger** over the crossroads (the trigger tool in the palette on the right),
   then double-click it.
3. Set **Fires when** to **Player Inside**. Now the trigger fires as soon as one of the
   player's units is inside its area.
4. Open the **Scripts** section and click into the box **When it fires**. Type:

```
radio("Good work. Hold at the crossroads and wait for orders.")
```

5. Press **OK**, save, and press **Play Test**. Drive a unit into the area and listen.

## What happened

- The trigger watches its area. When a player unit drives in, it **fires**.
- When it fires, the game runs the script in **When it fires**.
- The script has one instruction, [radio()](../functions/radio.md), which makes HQ speak.

## Doing two things

A script can have as many lines as you like. They run one after another:

```
radio("Good work. Hold at the crossroads.")
objective("bridge").complete()   // tick off the objective with the id "bridge"
```

The second line marks a briefing objective as done. You will learn how that works in
[Units, objectives and triggers: objects](../lessons/08_objects.md).

## Waiting between lines

[sleep()](../functions/sleep.md) makes the script wait before the next line:

```
radio("Hold at the crossroads.")
sleep(60)                        // wait one minute of mission time
radio("Engineers are on their way to you.")
```

> **Tip:** `sleep` counts mission time. If the player pauses the game, the wait pauses too.

**Next:** [Values and variables](../lessons/03_values_and_variables.md).
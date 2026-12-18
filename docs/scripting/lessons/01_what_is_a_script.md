# What is a script?

A script is a list of instructions for the game, written as text. The game reads the
instructions from top to bottom and does what they say.

Here is a complete script. It has one instruction:

```
radio("All units, this is HQ. The bridge is clear.")
```

When the game runs this line, HQ says *"All units, this is HQ. The bridge is clear."* on the
radio. That is all a script is: lines like this one.

## Where scripts live

In the scenario editor there are two places to write scripts:

1. **Trigger boxes.** Every trigger (the areas you place on the map) has three script boxes:
   - **Condition**: a question the game asks again and again: *"should this trigger fire
     now?"*
   - **When it fires**: what to do when the trigger fires.
   - **When it stops**: what to do when the trigger stops being true.

   Double-click a trigger on the map to see them, under **Scripts**.
2. **The mission script** (Attributes ▸ Mission Script): one big script for the whole
   scenario. Things that many triggers share go here, and it is where you react to events.
   See [The mission script](../lessons/06_mission_script.md).

## What the instructions look like

Most instructions are **functions**: a name followed by brackets. The brackets hold the
information the function needs:

```
radio("Contact front!")   // say something on the radio
sleep(30)                  // wait 30 seconds
endMission()               // end the mission (nothing needed in the brackets)
```

Everything after `//` on a line is a **comment**: a note for people reading the script. The
game skips it. Use comments to explain what your script does.

> **Tip:** text that the game should say or show is always written between quote marks:
> `"like this"`. Numbers are written without them: `30`.

## The editor helps you

While you type, the script box checks your script. When something is wrong, the line turns
**red** and a message below the box says what is wrong. Hover the red line to see the message
too. You cannot break anything by typing: try things out!

**Next:** [Your first trigger](../lessons/02_first_trigger.md).
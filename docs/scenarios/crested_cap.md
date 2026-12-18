# Crested Cap Checkride: story and mission flow (draft)

The first mission of the NATO campaign *Autumn To Fire 83'*. A tutorial dressed as a troop
evaluation during Able Archer 83 that turns into the first hours of a Warsaw Pact invasion.

Status: **built** (`src/data/scenarios/us_crested_cap.json`), play-test pending. Where the build
differs from this draft, see **As built** at the end.

## Setting

- **When:** Thursday 10 November 1983, 0600 to about 1100 (mission clock compressed by speed).
  Able Archer 83 (7–11 Nov) is running: NATO's command post exercise, the last part of the
  autumn exercise season *Autumn Forge 83*. In the real world it frightened the Soviet
  leadership; in our story the fear goes one step further.
- **Where:** Wildflecken Training Area in the Rhön hills, about 30 km south of Fulda, just
  south of the Fulda Gap. A new real-world map, small (about 4 × 3 km), with the Sinn
  valley for the bridging lane.
- **Weather:** November: low cloud, drizzle early, clearing later; cold. Fog in the valley at
  the start lifts as the morning goes on (fits the tutorial: the player first works by radio,
  then sees more).

## The player

- **Who:** Commander of **A Troop, 1st Squadron, 11th Armored Cavalry Regiment** (the
  "Blackhorse" regiment, Fulda), callsign **SABRE 6**. The troop is at Wildflecken for a
  troop evaluation ("checkride") while the higher headquarters play Able Archer on paper.
- **Seat:** the HQ table in the troop's command post tent. Everything is done the way the
  game is played: radio, map, pens, counters, documents, clock.
- **Voice of guidance:** the troop's **First Sergeant** (in dialogs; dry, patient, has done
  this a hundred times) and **RANGE CONTROL** (radio: rules, lane starts and stops). Together
  they are the tutorial.

## Who is on the map

Player (all with **MILES gear and blank ammunition** until the end):

| Callsign | Unit | Joins |
|---|---|---|
| ALPHA | 1st Platoon, scouts (M113A2, M901 ITV) | start |
| BRAVO | 2nd Platoon, scouts | start |
| CHARLIE | 3rd Platoon, tanks (M60A3) | lane 2 |
| DELTA | 4th Platoon, tanks (M60A3) | lane 2 |
| ECHO | Mortar section (M106A1, 4.2 in) | lane 4 |
| FOXTROT | Engineer platoon, 58th Engineer Company (attached; AVLB bridge layer) | lane 5 |
| GOLF | Troop trains: fuel and ammunition trucks | lane 6 |

The player picks the units for these slots before the mission, as always. Slots for units
that join later are linked to that lane's trigger: the unit drives in when the trigger fires.
That keeps the first minutes simple: two platoons, then more. Details in **Units** below.

Others:
- **OPFOR:** a Bundeswehr Panzergrenadier company (Marder, Leopard 1) playing the enemy with
  NVA tactics, also with MILES. Callsign **ROT** (red). Historically the Bundeswehr
  had its own laser system only later; for the game we say the OPFOR was fitted with MILES
  for the exercise.
- **RANGE CONTROL:** voice only.
- **TIGER:** a US tank company firing **live** gunnery on the tank range at the north edge of
  the map. This is the adjacent friendly unit that fights at the end, because it is the only
  unit on the range with live rounds.
- **The enemy (end only):** an **NVA reconnaissance patrol** (BRDM-2, from the NVA's
  4th Motorized Rifle Division at Erfurt) leading for a Soviet regiment, and Soviet
  helicopters overhead. Soviet + NVA together, NVA seen first.

## Flow

Each lane is one objective on the briefing clipboard. A lane opens when the last one is done;
RANGE CONTROL announces it. The First Sergeant's dialogs point at the table item they talk
about (`pointAt`). The clock is stopped until lane 1 asks the player to start it.

### Lane 1: Command post (clock stopped)

Teaches the table and the radio.
1. Dialogs: the briefing folder, the map, the radio, the clock.
2. **Radio check:** "Alpha, this is Sabre 6, radio check, over." Each platoon answers.
3. **Position reports:** ask Alpha and Bravo for their positions; place a counter for each.
4. **Graphics:** draw the phase lines and the lane boundaries from the briefing on the map
   (pens), and mark Checkpoint 1.
5. **Start the clock**, try speeds.

### Lane 2: Tactical road march (CHARLIE and DELTA join)

Teaches moving units.
1. Move the troop to the assembly area at Checkpoint 1 by place name, then by grid reference.
2. Scouts lead, tanks follow; *hold* and *move* again; follow a road vs. cross-country.
3. A status report on arrival: fuel, ammunition, strength.

### Lane 3: Movement to contact (MILES)

Teaches finding and fighting the enemy, safely.
1. Send the scouts to *recon* the lane ahead; the tanks overwatch from the ridge.
2. The scouts spot ROT's outpost: a **contact report** comes in; mark it with a red counter.
3. *Hold fire* until the tanks are in position, then *open fire*. MILES "kills" are announced
   by the umpire: a hit vehicle stops, its light flashes, it is out of the lane (no real
   losses). ROT withdraws when beaten.
4. **First sign:** during the fight, a dull thumping to the north-east. RANGE CONTROL: "That's
   the artillery range, Sabre, carry on."

### Lane 4: Break contact (ECHO joins)

Teaches indirect fire and withdrawing.
1. ROT counter-attacks with more vehicles than the troop can stop.
2. Call a **smoke** fire mission from the mortars between the troop and ROT.
3. Order a *retreat* behind the smoke to the next phase line.
4. **Second sign:** the radio net breaks up in bursts of noise (jamming); RANGE CONTROL loses
   contact for a minute, then says it's "atmospherics".

### Lane 5: River crossing (FOXTROT joins)

Teaches engineers.
1. The bridge over the Sinn is "destroyed" (exercise rule; the script really blows it). Order FOXTROT to build a
   bridge at the crossing site.
2. Cover the site with the tanks; cross scouts first, then the rest.
3. **Third sign:** two jets very low overhead, westbound, not on any exercise schedule.
   Distant sirens from the town.

### Lane 6: Resupply and the turn (GOLF joins)

Teaches supplies, then the story turns.
1. Check the troop's fuel; send GOLF to refuel the tanks.
2. **"ENDEX, ENDEX, ENDEX."** RANGE CONTROL ends the exercise early. Then, in a different
   voice: "*All stations, this is no drill. Real world. Real world.*" Orders: stop training,
   remove MILES, draw live ammunition at the range ammunition point.
3. TIGER, on the north range, calls contact: vehicles coming down the forest track from the
   north. Their fight is on the radio and on the map (spotting reports, smoke, gunfire). The
   player's scouts, if near, can see it and report, but have no live rounds yet.
4. Send GOLF to the ammunition point and bring live rounds to the platoons (resupply).
   The troop switches from blanks to live.
5. TIGER beats off the patrol: a burned-out **BRDM-2 with East German markings** on the
   forest track. Helicopters are heard to the north.
6. **FRAGO** (fragmentary order) from squadron: move to the troop's wartime positions (GDP)
   near the border. The mission ends when the troop leaves by the north-west road.

Debrief: the lane scores, then one line: *"0947: first Warsaw Pact units crossed the inner
German border at Point Alpha."*

## Units (to build)

Ammunition is counted in real rounds. Combat will spend real amounts per shot (one main-gun
round, one missile, a machine-gun burst). Equipment is listed per vehicle type, with each
weapon, its count and its ammunition. **Checked** = confirmed in a source; **to check** = still
open.

### Player: A Troop, 1-11 ACR

| Callsign | Unit | Vehicles | Weapons and loads |
|---|---|---|---|
| ALPHA, BRAVO | Scout platoon | 4 × M113A2, 2 × M901 ITV | per ITV: TOW 12 (2 ready + 10 stowed, **checked**); per M113A2: M2 .50 cal, M60 7.62 mm, M72 LAW (loads **to check**); rifles |
| CHARLIE, DELTA | Tank platoon | 4 × M60A3 | per tank: 105 mm 63, M85 .50 cal 900, M240 coax 7.62 mm about 5,950 (**checked**) |
| ECHO | Mortar section | 3 × M106A1, 4.2 in | rounds per carrier **to check** (88 often quoted); HE, smoke and illumination split **to decide** |
| FOXTROT | Engineer platoon, 58th Engineer Company | M113A2 squads, 1 × M60 AVLB | demolitions, mines, 1 bridge (counts **to check**) |
| GOLF | Troop trains | fuel tanker, ammunition carrier | vehicle types and loads for 1983 **to check** |

The troop has two scout and two tank platoons (the user's choice for clear roles). In 1983 an
ACR troop really had three mixed cavalry platoons ("H-series": leader's M113, two scout
sections of M113 + M901 ITV, four tanks each) and three M106 mortars. The M60A3 was also a
choice: sources say the 11th ACR started getting the M1 in 1983.

### Others

| Who | Unit | Vehicles | Notes |
|---|---|---|---|
| TIGER | US tank company on the live range | 2 platoons of 4 × M60A3 + HQ 2 × M60A3 | live ammunition; plays itself (AI) |
| ROT | Bundeswehr OPFOR | Panzergrenadier platoon with Marder 1A1 (20 mm 1,250, MG3 5,000, MILAN 4–5: **checked**); Panzer platoon with Leopard 1 (version and loads **to check**) | MILES |
| NVA recon | Aufklärungs (recon) platoon, 4th Motorized Rifle Division | BRDM-2 (14.5 mm 500, 7.62 mm 2,000: **checked**); number per platoon **to check** | live |

Sources: R. Mark Davies, *USA 1980s TO&Es* (fireandfury.com); M60, M901, Marder and BRDM-2 data
from FAS, afvdatabase and Wikipedia.

## Scoring

Objectives per lane (completed / failed), MILES losses count against the score, the time
taken counts for it. The ending objective (move out with live ammunition) is required.
A player who loses a whole lane to MILES fails it but goes on: the tutorial never blocks.

## Things the game needs for this (for the build step)

Checked against what exists now:

| Needed | Exists? |
|---|---|
| Real-world terrain import with a river | yes (terrain importer); clean-up by hand |
| Dialogs pointing at table items, waiting for the player | yes |
| Custom radio commands ("radio check") | yes |
| Moves, recon, hold, fire discipline, smoke missions, retreat, bridging, resupply | yes |
| Units joining the player mid-mission | yes: units and deployment slots linked to a trigger |
| **MILES / exercise mode**: hits put a unit out of action, no losses; umpire reset; switching to live ammo | yes |
| Radio from other stations (RANGE CONTROL, TIGER, squadron) with their own name/voice | yes |
| Sounds from scripts (distant artillery, jets, sirens) | yes |
| Jamming bursts on the radio | yes |
| Enemy units appearing on cue | yes (trigger link) |
| Named map marks as places in orders ("move to Checkpoint Kilo") | yes: labelled stamps |
| Mission ends when units leave by an exit area | yes (trigger + `endMission`) |

## Decided

- Callsigns: the player is **SABRE 6**; the troop's units use NATO phonetics (ALPHA, BRAVO,
  CHARLIE...).
- Bundeswehr OPFOR with MILES is fine as game fiction.
- The old intro video stays until an updated video is made from this story.
- Length: aim for about 30 minutes at normal speed; tune it by play-testing (lanes 2 and 4 are
  the ones to shorten first).

## As built

What the scenario file does differently from the draft above:

- **Start 0730**, not 0600: at 0600 in November it is dark, and lane 1 is about the map.
- **Lane 1**: radio check ("All stations, this is Sabre 6, radio check, over") and three drawn
  lines. No position reports or counters yet, and the clock runs from the start (the table
  starts the mission at once).
- **Places**: Checkpoint Kilo (652 819), ROT's outpost near 646 817, tank overwatch 652 816,
  PL COPPER 640 819, crossing site 635 817, assembly area 632 816, release point 614 816. The
  outpost sits in the open field west of Kilo because most of the map is woods: from almost
  anywhere else nobody can see it beyond 100 m.
- **Lane 4**: "fall back to Copper" (orders can now name where to fall back to).
- **Lane 6**: refuelling counts when both tank platoons are above 90 % fuel.
- **ENDEX**: GOLF brings the rounds (no separate ammunition point). A platoon counts as soon
  as its first live rounds arrive; a full combat load takes GOLF most of an hour.
- **Debrief line** about Point Alpha: not possible yet (no scripted debrief text).
- **ROT** stays on the enemy side after ENDEX; the script sends both platoons off the map.
- A headless play-through (`src/tests/domain/mission/test_crested_cap.gd`) takes about 42
  minutes of mission time with generous waits.

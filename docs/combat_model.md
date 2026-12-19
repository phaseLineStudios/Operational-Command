# Combat and equipment model (plan)

Status: **plan, agreed decisions**. Replaces the unit-wide combat of the rewrite's phase 3,
which carried the old game's formulas over (see "What is wrong now").

A unit stays **one unit**: one callsign, one counter, one voice; orders go to the unit. Its
vehicles and teams are simulation detail: who is armoured, who fires what, who gets hurt.

## What is wrong now

1. Every shot causes at least one casualty, so a rifle kills a tank crewman every 4 s.
2. Casualties per hit are divided by the target's strength: almost every shot costs 1 man.
3. A unit fires all its weapons as one lump, also those out of range.
4. Range does not change the chance to hit.
5. Armour is one unit-wide "defense" number that stops at most 85 % of anything.
6. Vehicles are a 0–1 "equipment" bar, not vehicles; losing them does not remove their guns.
7. A unit with any vehicle is all vehicle: dismounts get armour, nobody knows who rides where.
8. Artillery and mines ignore armour.
9. Every weapon fires every 4 s; one target per unit.
10. The `attack` stat is unused.

## Content

Three kinds, shared: a vehicle or weapon is researched once and used by every unit.

**Weapon** (`data/weapons/<id>.json`), e.g. `m68_105mm`, `m2hb`, `tow`, `rpg7`, `m16a1`:
- name; supply class (`Ammo.Type`: TANK_GUN, ATGM, ...), the stock it draws from;
- kind: kinetic (KE), shaped charge (HEAT), or none (bullets, HE);
- penetration, mm steel equivalent, at a reference range (KE falls off with range, HEAT not);
- effect on people (blast / bullets) per shot;
- effective and maximum range, minimum range (missiles arming);
- rate of fire (aimed shots or bursts per minute), rounds per shot;
- fire control class (below); missile flight speed for guided weapons.

**Vehicle** (`data/vehicles/<id>.json`), e.g. `m60a3`, `m113a2`, `m901_itv`, `brdm2`:
- name; crew; passenger seats;
- armour, front and side/rear, each KE and HEAT (mm steel equivalent);
- mounted weapons (weapon id, count) with rounds stowed per weapon;
- mobility profile, road and cross-country speed;
- sights: day optics, image intensifier, thermal (night, smoke); size and engine noise for
  spotting.

**Unit** (`data/units/<id>.json`) lists:
- vehicles: vehicle id and count (e.g. 4 × `m113a2`, 2 × `m901_itv`);
- teams: name, men, personal and team weapons (with rounds carried), the vehicle they ride in
  (e.g. "scout team 1: 3 men, 2 × M16A1, 1 × M60, rides M113A2 #1");
- everything else as now (symbol, cost, morale, logistics, doctrine).
Strength is no longer typed in: it is every crew and team member. `attack` and `defense` go.

## In the simulation

`SimUnit` gets a list of `SimVehicle` (state: working / immobilised / weapons out / destroyed;
crew alive; passengers aboard; rounds per weapon; facing) and `SimTeam` (men, weapons left,
mounted or not, which vehicle).

**Facing**: a vehicle faces where it drives; standing, it turns to its target and keeps that
facing. A shot's angle against that facing picks front or side armour.

**Firing**: every weapon fires on its own cycle (its rate of fire), at a target it can reach,
choosing what it is good at: anti-tank weapons at vehicles, machine guns and rifles at people.
Units still fire only at what they (or their side's reports) see.

**Hit chance**: from the weapon's fire control class and the range, then the existing factors
(light, weather, woods, moving shooter, moving target, height). Classes, roughly:
- hand-held (rifles, RPG): good only close;
- optical, unstabilised (BRDM-2 KPVT, older guns);
- optical with stabiliser / rangefinder (Leopard 1);
- laser rangefinder + ballistic computer (M60A3);
- guided missile (TOW, MILAN): high and flat until maximum range, slow to fly.

**A hit on a vehicle**: penetration (KE or HEAT, at that range) against the facing's armour.
- No penetration: nothing, or rarely damage outside (optics, tracks).
- Penetration: a roll for immobilised / weapons out / destroyed, and casualties among crew and
  passengers inside. A destroyed vehicle takes its guns and stowed rounds with it; survivors
  bail out as a team on foot with their personal weapons.

**A hit on people**: casualties by the weapon's effect on people, cover and dug in. Only people
outside vehicles take this in full; small arms do nothing to people under armour.

**Artillery and mines**: blast hurts people outside; against vehicles only a near hit can
immobilise or knock out (thin top or belly armour), a mine strike most often immobilises.

**MILES**: a MILES hit puts out one vehicle (or one man) for the exercise, not the whole
unit at once; the unit is out when all of it is.

**Pace** (user's choice, 2026-12-19, after platoons were wiped out in one volley): a weapon
takes `CombatSystem.AIM_S` (4–10 s by fire control) to lay on a target it was not aimed at,
so the sighting report goes out before the first shot; a laser hit that would go through
puts the vehicle out only half the time (`VehicleDamage.MILES_KILL`), the rest are near
misses; each MILES-killed vehicle counts once and stops firing.

**Scouts** (`ReconSystem`): on a recon order they halt at the first sight of an enemy they had
not seen, to watch and report; shot at, they pull back 300 m away from the enemy (a fall-back
goes on under fire) and keep watching. A new order sends them on past enemies they know.

**Dismounts**: teams get out on their own when the unit defends, scouts on foot, or is under
fire standing still, and mount up for a move; "Alpha, dismount" and "Alpha, mount up"
override that until the next move order. Teams on foot move at foot speed; a unit with teams
out moves at the speed of its slowest part.

**Spotting** (vehicles): a target's size and engine noise set how far it is seen or heard;
thermal sights see at night and through smoke, image intensifiers at night only. An observer
unit sees with its best working sight.

## Everything that changes with it

- **Supply**: rounds go into vehicles (and teams) one by one; fuel stays per unit.
- **Morale**: losing a vehicle hurts more than losing a man; crews of knocked-out vehicles.
- **Campaign**: saves keep each vehicle's state and each team's men; between missions the
  equipment pool repairs damaged vehicles, the replacement pool refills crews and teams.
- **Debrief**: vehicles lost and damaged by type, men lost.
- **Radio**: status reports say vehicles working ("three of four tanks up").
- **Scripts**: unit fields for vehicles (`vehicles`, `vehiclesLeft`) and teams on foot.
- **Unit card, sim overlay**: vehicles and teams.
- **Editors**: weapon and vehicle tabs; the unit editor lists vehicles and teams.

## Data to research

For the eight 1983 units: M60A3, M113A2, M901 ITV, M106A1, M60 AVLB, M548, M49 tanker,
Leopard 1A?, Marder 1A1, BRDM-2; weapons M68, M85, M240, M2HB, M60, M16A1, M72, TOW, Dragon,
4.2 in mortar, 105 mm L7 (Leopard), MG3, Rh 202, MILAN, KPVT, PKT, AKM, RPG-7. Each number
noted with its source.

## Defaults I will take unless told otherwise

- Bailed-out crews become a team on foot with pistols and rifles, part of the same unit.
- A unit picks targets per weapon, but all its weapons fire at what the unit sees.
- Fuel stays one figure per unit.

## Open items

Anything a step leaves undone goes here, and is checked before each step is closed. Fixed
items are removed.

- Measured figures for `Sights` (night-sight light levels, vehicle signature, hearing
  distances): kept as labelled estimates (user's choice, 2026-12-19). They are in DTIC reports
  ADA051650 and ADA205591, which refuse automated downloads; swap them in if the PDFs are
  supplied.
- Aim times (`AIM_S`) and the MILES kill chance are labelled estimates, tuned for pace;
  replace them with drill timings / MILES kill tables if sources turn up.
- Optimisation pass: `test_contours` `test_real_maps_build_quickly` and the pathfinding timing
  test fail under load (pass alone).

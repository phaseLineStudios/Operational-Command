# Operational Command rewrite: feature inventory and plan

Draft for review, 2026-12-13. Nothing has been rewritten yet.

## How this was built

I read every one of the 221 scripts (about 51,000 lines) at the level of their doc comments, signals and functions. I followed the code wherever behaviour mattered: the command grammar, order execution, combat, scoring, scene flow and the editors. I also read the 61 scenes, the content data, the design documents and the git history. I checked which scripts and scenes are actually created at runtime, because several exist in the repo but never run.

**Status key**

- **OK**: exists and is wired into the game. I have not play-tested each of these, so "OK" means "present and connected", not "bug-free".
- **Partial**: works, but part of it is missing or broken (details given).
- **Dead**: the code exists but nothing ever creates or reaches it.
- **Stub**: a placeholder with almost no behaviour.
- **Missing**: referenced, but the file does not exist.

---

## 1. Feature inventory

### A. Game flow and campaign

| # | Feature | Status | Notes |
|---|---|---|---|
| A1 | Main menu | Partial | Campaign, Editor submenu (Scenario / Terrain / Campaign), Settings, Quit, animated Germany map, music. **Scenarios** and **Multiplayer** buttons point to scenes that don't exist. |
| A2 | Campaign select | OK | Campaign list and details; new save, continue last save, pick a save (load / delete). |
| A3 | Mission select | OK | Campaign map with mission pins positioned from scenario data; missions locked until the previous ones are completed; details card; start. |
| A4 | Mission intro video | OK | Video with subtitle track, hold Space to skip, mouse auto-hide. Skipped when the scenario has no video. |
| A5 | Briefing | OK | Whiteboard with pinned documents and photos; click to open a zoomable viewer. FRAG-order structure (enemy, friendly, terrain, weather, start time, mission, objectives, execution, logistics). |
| A6 | Unit selection / deployment | OK | Mission slots with role restrictions; recruitable unit pool with role filters and text search; drag-and-drop; points budget; unit stats inspector; logistics (equipment and ammo pools, resupply); replacements (personnel reinforcements); deploy produces the mission loadout. |
| A7 | Loading screen | OK | Shown while the simulation initialises, with mission card details. |
| A8 | HQ mission | OK | See sections B–G. |
| A9 | Debrief | OK | Outcome, objective results, score, casualties, unit performance table, award a commendation (gives +25 XP to the recipient), Continue / Retry. |
| A10 | Unit management screen | Dead | `unit_mgmt.tscn` with a reinforcement panel. Nothing navigates to it; replacements were folded into unit selection instead. |
| A11 | Pause menu | OK | Resume, Restart, Settings, back to Scenarios, Main Menu, Exit to Editor (when playtesting). |
| A12 | Settings | OK | Video: window mode, resolution, vsync, render scale, FPS cap. Audio: per-bus volume, output device, input (microphone) device. Controls: rebind actions including push-to-talk, reset to defaults. Saved to `user://settings.cfg`. |
| A13 | Campaign saves | OK | Multiple saves per campaign. Stores completed / current / furthest mission, playtime, mission start states and per-unit state (strength, injured, equipment, experience). Surviving units earn experience after each mission. **Bug: experience, like morale (D4), is written to the shared unit template.** Disbanding or merging understrength units is in the design document but was never built. |
| A14 | Mission resolution and scoring | OK | Objectives (pending / success / failed) each worth a score; outcome Success / Partial / Failed / Aborted; casualties and units lost recorded and written back to the save. |
| A15 | Play-test mode | OK | Launch a scenario from the scenario editor and return to it afterwards. |

### B. HQ table (the diegetic command post)

| # | Feature | Status | Notes |
|---|---|---|---|
| B1 | Table camera | OK | First-person pan within bounds, tilt, smoothing. |
| B2 | Physical props | OK | Pick up, carry and drop with physics; inspect mode for documents; collision sounds. Props: three documents, field manual, protractor, three pens, eraser. The field manual and protractor have no behaviour beyond being props. |
| B3 | Tactical map on the table | OK | Terrain rendered into a viewport on the table mesh; grid-coordinate readout under the mouse. |
| B4 | Drawing on the map | OK | Black, blue and red pens and an eraser; held as physical props; session-only; scenario drawings preloaded. |
| B5 | Unit counters (manual markers) | OK | Click the drawer to open a dialog, then spawn physical NATO-symbol counters; counters for the player's units are created at start. |
| B6 | Clipboard documents | OK | Intel document, live radio transcript, briefing; paginated. |
| B7 | Mission timer | OK | Physical buttons: pause, 1× and 2× speed. |
| B8 | Radio and push-to-talk | OK | Radio prop; PTT key opens the microphone to speech recognition. |
| B9 | Radio subtitles | OK | Shows partial and final recognition text and suggests valid next words for the command being spoken. |
| B10 | Mission dialogs | OK | Modal messages raised by scenario triggers, optionally pausing the game. |
| B11 | Environment | OK | Time of day (sun and moon), sky presets, rain, fog, wind, forest environment with level-of-detail tree spawning, post-processing. |

### C. Voice and radio

| # | Feature | Status | Notes |
|---|---|---|---|
| C1 | Speech to text | Partial | Vosk via the `vosk_gd` extension; recognition limited to the command vocabulary. Several grammar words aren't in the speech model's vocabulary and are dropped: "xray", "sitrep", "illum", "frag", "juliett", the hyphenated directions and the digits 0–9. |
| C2 | Command grammar | OK | NATO-alphabet callsigns plus scenario callsigns, action synonyms, compass directions, spoken numbers, distances (m, km, "clicks", grids), terrain label names, multiple orders in one transmission, filler words ignored. |
| C3 | Order types | Partial | MOVE (direction and distance, to a grid, to a named place, to another unit, "direct" for a straight line), HOLD, CANCEL, ATTACK, DEFEND, RECON, FIRE (artillery: ammo type and number of rounds), REPORT (status / position / contact / supply), ENGINEER (mines / demolition / bridge), RETREAT (moves at least 500 m away from threats), CUSTOM. **ATTACK, DEFEND and RECON never change the unit's posture**: they call methods that don't exist, so they act as plain moves. |
| C4 | Custom mission commands | OK | Scenarios define extra keywords and grammar that fire a trigger or are routed as an order. |
| C5 | Route preference | OK | Phrases such as "via roads" bias pathfinding. |
| C6 | Unit acknowledgements | OK | Voice lines per order type, read from data. |
| C7 | Automatic unit reports | OK | Ammo and fuel low / critical, resupply and refuel started or exhausted, movement blocked, order failures. |
| C8 | Text to speech | OK | Piper via the `piper_gd` extension, streaming voice for unit replies. |
| C9 | Radio effects | OK | Squelch, static, signal fading and dropout on the radio audio bus. |

### D. Simulation

| # | Feature | Status | Notes |
|---|---|---|---|
| D1 | Simulation loop | OK | Fixed-step and deterministic (seeded random numbers); states Init / Running / Paused / Completed; time scale; unit snapshots; contact list. |
| D2 | Movement and pathfinding | OK | A* over a terrain grid with separate profiles for foot, wheeled, tracked and riverine units; costs from surfaces, slope and roads; asynchronous grid rebuild; arrival estimates; direct moves; patrol; hold area. |
| D3 | Line of sight and spotting | OK | Attenuated by terrain and elevation. |
| D4 | Combat | Partial | Damage from attack power, defence, range, terrain, elevation and weather; ammo gating; anti-vehicle weapons; retreat, surrender and destruction. **Bug: combat changes morale on the shared unit template, so every instance of that unit type is affected.** |
| D5 | Morale | Partial | Steady / Shaken / Broken, nearby-ally effects. Only partly connected to combat (see D4). |
| D6 | Ammunition | OK | Capacities per ammo type, consumption, low / critical / empty thresholds, resupply from supply units within range. |
| D7 | Fuel | OK | Consumption from movement and slope, low / critical / empty, units immobilised when empty, refuelling. |
| D8 | Artillery | OK | Fire missions, ammo types, shot / splash / impact events, damage-assessment reports from observers. |
| D9 | Engineers | OK | Lay mines, place demolitions, build bridges. (Rewrite adds: clear a minefield.) |
| D10 | Environmental behaviour | Dead | Units getting lost in poor visibility, bogging down, terrain slowdowns. Code and data classes exist, but nothing ever creates the system. |
| D11 | Combat modes and behaviours | OK | Hold fire / return fire / open fire; careless / safe / aware / combat / stealth. |
| D12 | Mission end | OK | Completing the mission leads to the debrief. |

### E. Enemy and friendly AI

| # | Feature | Status | Notes |
|---|---|---|---|
| E1 | Scripted unit tasks | OK | Per-unit task chains authored in the scenario editor: move, defend, patrol, wait, set behaviour, set combat mode. |
| E2 | Trigger-synced tasks | OK | Tasks held back until a trigger fires. |
| E3 | Doctrine behaviour | Partial | The design document and code comments promise flanking, delaying and ambushes, but the AI only executes authored tasks. |
| E4 | Non-playable friendly units | OK | Allied units placed in a scenario run their own tasks. |

### F. Scenario scripting (triggers)

| # | Feature | Status | Notes |
|---|---|---|---|
| F1 | Area triggers | OK | Circle or rectangle areas; presence modes (player / friend / enemy inside or not inside); required duration; run once; timers. |
| F2 | Trigger expressions | OK | Condition, on-activate and on-deactivate expressions run in a restricted sandbox. |
| F3 | Trigger API | OK | Mission time and state, objectives (complete / fail / set / query), units in an area, find a callsign by role, last radio command, global variables, dialogs and tutorial dialogs, drawing checks, scheduled actions. |

### G. Map and symbology

| # | Feature | Status | Notes |
|---|---|---|---|
| G1 | Map renderer | OK | Layers: surfaces, lines, points, labels, elevation contours, coordinate grid, margins with title, scenario stamps, pathfinding debug view. |
| G2 | Terrain types ("brushes") | OK | 12 types (woodland, brushland, marsh, water, built-up area, building, primary road, secondary road, trail, creek, power line, bridge), each with movement, line-of-sight and defence modifiers and its own drawing style. |
| G3 | NATO symbols | Partial | Generated textures: four affiliations, 14 unit types, unit sizes. **The modifier (HQ / bridge / EOD, supply / air-defence / airborne / amphibious / tracked ...), planned / present and reinforced / reduced options were only enum lists in a test scene; the renderer never drew them.** |

### H. Editors

| # | Feature | Status | Notes |
|---|---|---|---|
| H1 | Terrain editor | OK | New / open / save / save as; terrain settings; tools for elevation (raise / lower / smooth), surface polygons, lines, points and labels; brush preview; undo / redo; exit confirmation. |
| H2 | Scenario editor | OK | New scenario (pick a terrain); weather and date; briefing editor (FRAG text and board items); objectives; deployment slots (roles, callsigns); place friendly and enemy units, playable or not; unit settings (callsign, affiliation, combat mode, behaviour); place tasks and link them into chains; task settings; place and configure triggers; custom commands; drawing (freehand, stamp, eraser); scene-tree panel; selection, dragging and linking; delete with reference repair; undo / redo; save / open / save as (JSON); unsaved-changes check; notifications; play-test. |
| H3 | Unit editor | OK | Create and edit unit types (stats, equipment, ammo, icons) and save them to `data/units`. |
| H4 | Campaign editor | Stub | Only a Back button. Built in phase 8 (see Phase 8 findings). |

### I. Audio

| # | Feature | Status | Notes |
|---|---|---|---|
| I1 | UI sounds and music | OK | Persistent manager; random UI sound variants; music crossfades. |
| I2 | Combat audio | OK | Artillery outgoing and impact sounds; distant combat. |
| I3 | Environment ambience | OK | Changes with time of day and weather. |

### J. Debug and developer tools

| # | Feature | Status | Notes |
|---|---|---|---|
| J1 | Debug menu | OK | Log tab with filtering; scene loader; per-scene options discovered from nodes; save-file editor; mission tab. |
| J2 | Overlays | OK | Metrics display; simulation overlay on the map (paths, labels, strength / morale / fuel bars, recent combat). |
| J3 | Performance profiler | OK | F12 prints frame statistics. |
| J4 | Logging service | OK | Levels, captured engine log. |
| J5 | Test scenes | OK | Nine manual test scenes: ammo ×2, combat, fuel, NATO symbols, pathfinding, reinforcements, subtitle editor, TTS. |
| J6 | Dev utilities | OK | Subtitle editor, NATO symbol drawing tool, terrain serializer. |
| J7 | Unused UI | Dead | `HUD.gd`, `UnitMarkers.gd` and `InputSchema.gd` are never used. Their jobs are done by the 3D table instead. |

### K. Content and native code

- **Content**: 2 campaigns, 4 scenarios, 3 terrains, 20 unit types, 3 unit categories (US Army, Bundeswehr, NVA), 1 briefing, voice-line tables, default ammo capacities. All JSON.
- **Native extensions**: `vosk_gd` and `piper_gd` (C++). Treated as stable libraries and not rewritten (see assumptions).

---

## 2. Problems found in the current code

These are the reasons a rewrite pays off; the inventory above flags the feature-level ones.

1. **Silent no-ops.** 74 `has_method()` checks call methods only if they exist. At least three are missing (`set_posture`, `set_engagement_intent`, `clear_intent`), so orders silently do less than they claim.
2. **Shared template state mutated**: morale (D4) and experience (A13).
3. **Systems that are never created** (D10), plus dead screens and scripts (A10, J7).
4. **Classes reaching into each other's private methods**, for example the orders router calling `movement_adapter._resolve_label_to_pos()`, and editor tools calling `editor._set_tool()`.
5. **Orders and units passed around as loose dictionaries**, so typos and missing keys fail at runtime instead of at load.
6. **Very large classes** mixing concerns: `HQTable.gd` sets up terrain, simulation, radio, documents, counters, TTS and logistics warnings, and nine scripts exceed 700 lines.
7. **Debug prints left in gameplay code**, and a duplicate misspelled scene (`fual_refuel_panel.tscn`).
8. **Repository hygiene**: `*.import` files are git-ignored, so every fresh checkout regenerates resource IDs. The filename case mismatch (`ocMenuConfirmation.gd`) would break exports on Linux and macOS.

---

## 3. Architecture for the rewrite

### Principles

- **Layers with one-way dependencies.**
  - **Data**: Resources plus serialisation.
  - **Domain**: pure simulation, plain objects, no scene-tree access; runs headless and is deterministic.
  - **Services**: a few autoloads for engine-facing concerns (audio, speech, settings, saves, scene routing).
  - **Presentation**: scenes and UI.

  Presentation reads the domain and sends it commands; the domain never knows about presentation.
- **Signals up, calls down.** A node calls its children and listens to their signals. Siblings are connected by their parent, never by reaching across the tree.
- **Explicit dependencies.** Objects receive what they need through a `setup()` / constructor; no `get_node("../../..")`, no `has_method`, no calls to private methods.
- **Typed everywhere.** Static typing is enforced with GDScript warnings set to errors (untyped declarations, unsafe property access and calls). Orders, unit state and events become small typed classes instead of dictionaries.
- **Templates versus runtime state.** `UnitData` (the type) is never changed during play; each unit in a mission gets its own state object.
- **One interface for simulation systems.** Movement, line of sight, combat, morale, ammo, fuel, artillery, engineers and environmental behaviour each implement `tick(dt)` in a fixed order owned by the simulation world, so adding a system never touches the others.
- **Commands for undo.** Both editors share one undo / redo command framework instead of two separate history wrappers.
- **Versioned data.** Every saved file carries a schema version; loaders migrate older versions forward.
- **Small files.** Target under ~300 lines per script; the lint limit is lowered accordingly.

### Proposed layout (`src/`)

```
core/        logging, typed events, serialisation and versioning, scene router
data/        Resources: unit types, scenarios, terrain, campaigns, saves (+ migrations),
             each kind's scripts beside its JSON (e.g. data/units/)
domain/
  sim/       world, unit runtime state, systems (movement, los, combat, morale, ammo, fuel,
             artillery, engineers, environment), orders
  terrain/   terrain model, pathfinding grid
  scripting/ triggers, sandbox, trigger API
  ai/        task runner, AI controller
  radio/     grammar, parser, order mapping (no audio)
services/    autoloads: audio, speech-to-text, text-to-speech, settings, saves, content database
ui/          menus, flow screens, shared controls, theme
hq/          the HQ table scene and its props, map, documents, radio
editors/     terrain, scenario, unit and campaign editors + shared editor framework
debug/       debug menu, overlays, profiler
tests/       unit tests for data, domain and editors
```

### Testing

- A unit-test framework covers the data and domain layers: serialisation round trips, grammar and parser, pathfinding, every simulation system, triggers and AI.
- The simulation is deterministic, so whole-mission tests can replay a scenario with scripted orders and check the outcome.
- Scenes are checked through the existing smoke compile and live through Godot AI (run, screenshot, simulated input).

---

## 4. Phases

Built bottom-up, one layer at a time, each phase ending with tests passing. A **parity checklist** generated from section 1 is ticked off feature by feature; nothing old is deleted until its replacement is checked.

| Phase | Scope | Done when |
|---|---|---|
| 0 ✅ | Foundations: test framework, stricter lint and typing rules, folder skeleton, logging, events, serialisation and versioning | Tests and CI run on an empty skeleton |
| 1 ✅ | Data model and content loading, including migration of the existing JSON | Every existing campaign, scenario, terrain and unit file loads and round-trips |
| 2 ✅ | Terrain model, pathfinding, map renderer, NATO symbols | Maps render identically; pathfinding tests pass |
| 3 ✅ | Simulation: world, unit state, movement, line of sight, combat, morale, ammo, fuel, artillery, engineers, environmental behaviour | Headless mission tests pass |
| 4 ✅ | Radio: grammar, parser, order execution, speech wrappers, unit replies | Every order type parses and executes in tests |
| 5 ✅ | Triggers and AI | The existing scenarios' triggers and tasks behave as before |
| 6 ✅ | HQ table: camera, props, map, drawing, counters, documents, timer, radio, subtitles, environment | A mission can be played end to end with voice |
| 7 ✅ | Flow screens, saves, scoring, debrief | Full campaign loop from main menu to debrief and back |
| 8 ✅ | Editors: shared framework, terrain, scenario, unit, campaign | Existing content can be opened, edited and saved; play-test works |
| 9 ✅ | Audio, debug tools, polish; final parity pass; old code removed | Every checklist item ticked |

---

## 5. Assumptions (correct me if any are wrong)

- The game stays in **GDScript** on **Godot 4.7**, Forward+ renderer.
- Existing **assets** (models, textures, audio, fonts, videos) are kept as they are.
- The **native extensions** (`vosk_gd`, `piper_gd`) are kept; only their GDScript wrappers are rewritten.
- The manual **test scenes** (J5) become automated tests where possible. The subtitle editor and NATO symbol drawing tool stay as developer tools.
- Unused code with no feature behind it (`HUD.gd`, `UnitMarkers.gd`, `InputSchema.gd`, `SimEvent.gd`, the duplicate refuel panel scene) is not carried over.

## 6. Decisions (2026-12-13)

| Decision | Choice |
|---|---|
| Broken or unfinished features | **Build all four out fully**: attack / defend / recon postures (C3), environmental behaviour (D10), campaign editor (H4), AI doctrine behaviour (E3). |
| Existing content and saves | **Convert automatically**: new typed, versioned formats; loaders upgrade old JSON on load. |
| Repository workflow | **Clean branch**: old scripts removed on the rewrite branch; the old game stays runnable from `main` in a separate git worktree for comparison. |
| Test framework | **gdUnit4**. |
| Main menu "Scenarios" (A1) | **Build quick play**: standalone and custom scenarios outside a campaign, with nothing written to a save. |
| Main menu "Multiplayer" (A1) | **Keep as a disabled button**. The simulation stays deterministic and command-driven so co-op remains possible later. |
| Unit management screen (A10) | **Stays inside unit selection**; the dead screen is not carried over. |

### New work this adds to the phases

- Phase 3: real attack / defend / recon postures that change engagement, movement and spotting; environmental behaviour enabled and tested.
- Phase 5: doctrine-driven AI (flank, delay, ambush) on top of authored tasks, using the same task framework.
- Phase 7: quick-play screen; disabled Multiplayer button.
- Phase 8: full campaign editor (missions, order, map pins, briefing and video links).

### Phase 1 content findings (2026-12-13)

Fixed while converting, with the user's approval:
- The engineer platoon `us_11acr_58engr_pl` is now flagged `is_engineer`; no unit had the flag, so engineer abilities never applied.
- Rhine Bridge listed the recruit `frg_opfor_2_bundeswehr`, a unit later renamed `frg_bw_opfor_2`; the old game silently dropped it.
- Pre-placed scenario units no longer carry the `state` block the old editor saved by accident (Crested Cap's RANGE units started at strength 0). Persistence between missions is for the player's units, in the campaign save.
- Border Probe referred to its terrain by `terrain_path`, which the old loader ignored; it now gets Fulda Gap.
- Berlin Airlift's early flat layout kept its deployment slots (the old loader dropped them).
- The camelCase `isEngineer` / `isMedical` keys are read (three units).

Removed as dead or duplicate:
- `data/briefs/` (never loaded; briefings live inside scenarios).
- `data/ammo/default_caps.json` / `AmmoProfile`: filled empty ammunition with keys no system uses; thresholds are already unit defaults.
- The subtitle `.tres`, an exact copy of Crested Cap's inline cues.

Carried to later phases:
- Phase 3: a unit with no ammunition cap for a type its weapons use (e.g. `infantry_plt_1`, which has none) fires without using stock, as before.
- Phase 4: `data/voice/*.json` (radio suggestions, acknowledgements, auto responses) is converted with the radio.
- Phase 7: campaign "furthest mission" should follow campaign order, not the old numeric-suffix guess; unit states stay keyed by template id.

### Phase 2 findings (2026-12-13)

Decided with the user:
- Creeks (line cost 0) are impassable except where a bridge or road crosses; the old grid let units walk through them. Path starts and goals on blocked ground move to the nearest passable cell (up to 200 m).
- Symbol modifiers, planned status and reinforced / reduced marks are built for real. Modifiers are part of a unit type (`UnitData.modifier_1` / `modifier_2`, saved by name); status and strength are set per symbol by whoever shows it.

Changed on purpose:
- Contours: both marching-squares saddle cases are resolved correctly (the old code drew one wrong), lines are joined whole and really smoothed; labels every 400 m give about the old density (the old 200 m only looked sparse because lines were broken into short pieces).
- Holes inside merged areas are no longer filled twice (darker patch); tiled area symbols (marsh) get texture coordinates (the old fill sampled one texel); travel-time estimates sample every cell along a leg, not just its midpoint.
- The grid is baked with `Image.fill_rect` instead of one `set_pixel` per pixel; grids are built synchronously (~0.1-0.2 s per map and profile).

Content:
- Fulda Gap's height map is flat (0-1 m, from an 8-bit PNG); it was just as flat in the old game, so it has no contours. Repaint it in the terrain editor if hills were intended.
- Two brush files pointed at their symbol images with stale UIDs.

Carried to later phases:
- Phase 3: `Navigation` caches one grid per profile and road weight; keep road weights to a few fixed values (roads / cover / shortest).

### Phase 3 findings (2026-12-13)

Old features that did not work, rebuilt as decided with the user:
- Morale never ran (its tick looked up the scenario before one existed), combat changed morale on the shared template, and retreat / surrender only happened in a built-in test duel between two fake units. Now per unit: losses, fire and nearby units falling lower it, rest restores it; shaken units fire slower and hit less; broken units refuse orders and fall back; broken units under a third strength in contact surrender.
- Artillery did no damage ("good effect" was always reported) and smoke / illumination did nothing. HE now causes casualties within 50 m of each scattered impact (either side), smoke blocks sight, illumination cancels the night penalty; the report comes from a friendly unit that can see the target.
- Mines and demolition were empty stubs that used up a charge. Minefields (50 m radius) cause mine strikes to enemies driving through and are routed around by their own side; demolition removes bridges near the site; bridges join the mission's copy of the map, not the shared terrain file.
- Environmental behaviour (getting lost, bogging down) is enabled, with risks as rates per minute.

Bugs fixed on purpose:
- Fuel: every unit had 100 fuel, so foot infantry stopped dead after 5 km; foot units now use none, and vehicles burn a tenth as much (50 km on a full tank).
- Ammo resupply never moved any rounds (supply stock is stored as "equipment", which matched no ammo type); stock is now a general ammo pool. Every supply truck of one type drew from one shared stock on the template; each now has its own.
- Retreat always went south (a 1/d² weight was compared against 0.01); units hit while moving stopped for good; rate of fire used the real clock, so it ignored game speed; mortars' ammo caps were overwritten with their weapon counts (30 rounds became 2); out-of-ammo units kept firing; enemies only saw friends when friends saw them (contacts are now per observer).
- Spotting now also depends on night, fog and rain (needed for illumination to mean anything); morale weather drains are a tenth of the old (never-run) values so a storm does not break a unit in 20 minutes.

Changed or dropped:
- Behaviour speed (careless 1.25 ... stealth 0.6) now applies to every unit, not just AI-run ones; the never-read replay recording is gone; unit snapshot dictionaries are replaced by reading `SimUnit` directly.

Carried to later phases:
- Phase 4: the radio maps parsed orders onto `SimOrders` and phrases `SimEvents` (and `SimOrders.Result` refusals) as replies; label / grid-reference destinations are resolved there.
- Phase 5: mission end on objectives (the old auto-end) and patrol / hold-area tasks use `SimWorld.complete()` and `SimOrders.move`.
- Phase 6: the map shows enemies only when `SpottingSystem.is_spotted`; zones (smoke, minefields) need drawing.
- Phase 7: the player's deployed units are added with `SimUnit.create(placed, template, campaign_state)` and saved back with `to_state()`.
- Combat numbers have no working old game to compare against; tune them in play-tests.

### Phase 4 findings (2026-12-13)

Decided with the user:
- Grammar words are spoken forms the speech model knows ("x ray", "sit rep", "illumination", "north east", digit words); `SpeechVocabulary.missing` logs anything it cannot hear at mission start, and a test checks the whole grammar against the model's word list (`words.txt`, written by `python -m tools.vosk_words`).
- "Proceed cautiously" uses a real cover route (`PathGrid.Route.COVER`: open ground costs up to 4x, woods and towns 1x); "stick to roads" / "shortest route" pick `ROADS` / `SHORTEST`.
- Contact reports: the first call gives type, size, grid and the enemy's designation (its callsign); later calls use the designation. A contact is called when the side first sees an enemy and when the side loses it, not once per observer.
- "Fall back" / "pull back" mean retreat; "hold fire" / "open fire" / "return fire only" (and "cease fire", "weapons hold / free / tight", "fire at will") set fire discipline.

Old features that did not work:
- Route phrases: "stick to roads" lowered the road preference (0.5 of the default 1.0), "shortest route" was the default, "proceed cautiously" was clamped to the default. All three now change the route.
- ATTACK / DEFEND / RECON never set a posture (phase 3 built the postures; the radio now uses them, with route and "direct").
- Grid references lost leading zeros ("zero four five ..." became 45...); a grid followed by "three rounds" swallowed the 3; "2000 three rounds" became 20003 rounds.
- "Alpha move north 500 bravo hold" made BRAVO the move's target; a callsign after an action is now a target only when the order has no destination yet and no action follows.
- Partial speech text glued revisions on ("alpha move" then "alpha moves" showed "alpha move s"); Vosk's partial always holds the whole unsettled part, so it now just replaces the guess.
- Piper's sample rate was read from the wrong key (always the 22050 default), and the Norman voice pointed into Ryan's folder.
- The old missions' callsigns and labels: "Wildflecken" (us_crested_cap) and "Sandlofs" (wg_border_probe) cannot be heard by the speech model; orders to them only work typed. Content decision pending.

Changed or dropped:
- `unit_acknowledgments.json`, `unit_auto_responses.json` and `radio_suggestions.json` are merged into `data/voice/voice_lines.json` (`VoiceLines`); messages that were built in code are templates there. Suggestions come from the grammar, so the suggestions file is gone.
- MOVEMENT_STARTED is dropped: it repeated every move acknowledgement. New lines: broken / shaken morale, surrender, engineer work done or failed, lost / bogged / stuck and moving again, fire discipline acknowledgements.
- The radio queue paces messages in real time (speech runs in real time) and drops messages of units knocked out while waiting.
- Unit speed now reads true terrain cost; the road preference only steers routes (before, roads were both preferred and counted again as faster: 4x instead of 2x on primary roads).
- Missions were never freed (phase 3): the world's helpers held it back. They hold it weakly now, and radio handlers are methods, not lambdas; a test checks a dropped mission is freed.

Carried to later phases:
- Phase 5: reinforcements with callsigns outside the NATO alphabet must be added to the radio (`RadioNet.grammar.add_callsign` and a new vocabulary for `SpeechToText`); triggers read `RadioNet.last_transmission` and `custom_command_heard`.
- Phase 6: the radio prop calls `SpeechToText.start/stop` on push-to-talk, feeds `result` to `RadioNet.transmit`, calls `RadioNet.update` while `TextToSpeech` is not speaking, plays squelch / static (old `RadioSfx`, `RadioSignalModulator`), and shows `RadioNet.suggestions` in the subtitles. Optional: a Piper "finished" signal and Linux builds of both extensions (they are ours, in `dependencies/`).

### Phase 5 findings (2026-12-13)

Decided with the user:
- Trigger scripts keep the old language (statements, `var`, `if` / `elif` / `else`, `;`, `#`, sleep / sleep_ui, blocking dialogs, every old API function). A new interpreter (`ScriptProgram` / `ScriptRun`) parses them once and checks every function and name at mission load; problems are logged and listed in `TriggerSystem.problems`. Scripts can only call the API's own functions and a few built-ins.
- The mission ends when every objective is decided and no script is still running (2 s grace), when a script calls `end_mission()`, or when the player ends it. The old game ended only when all succeeded or all failed.
- A patrol loops while it is the last task or the next task waits on a trigger; otherwise it walks one lap.
- Each side has a commander (`Commander`) for the non-player units with no task left. Authors steer it with a `CommanderIntent` per side (posture DEFEND / ATTACK / DELAY / SCREEN, HOLD / TAKE / FALL_BACK areas), per-unit `PlacedUnit.control` (tasks then commander, tasks only, commander only) and `stay_put`, and trigger functions (`set_posture`, `add_commander_area`, `clear_commander_areas`, `give_to_commander`, `take_from_commander`). It plans from what its side has seen, fires its guns at what it sees now (never danger close), and difficulty only changes how often it re-plans and when the reserve joins. Old units default to stay put (exact position, author's fire discipline).
- Allies (non-player friendly units) call contacts on the radio, nothing else.

Old features that did not work:
- `fail_objective` completed the objective.
- Statements were split on every `;`, also inside strings; `var x := ...` declared a variable named "x :"; a line ending in a word like "command" was joined to the next ("and" matched its end).
- Two transmissions in one frame: triggers only saw the second. Triggers are now checked as each one is heard.
- A defend task's hold time was ignored; the patrol loop flag could not be set in the editor; enemy units without tasks stood still.

Changed or dropped:
- A trigger's required duration counts mission time only (not real time while paused). Presence counts units still fighting; `is_unit_destroyed` is also true for surrendered units.
- The old runner's "wait until contact" (not settable in the editor) and `synced_units` (editor-only, unused) are not used.
- Scripted tasks never re-order a player's unit; enemy and allied tasks are re-issued after a unit is turned aside (morale fall-back, stuck).

Content problems found (not changed; the author decides):
- us_crested_cap: `tutorial_unit_monitor` uses `armor_cs`, which is never set. `tutorial_units_dead_fail`'s condition `... and get_global("armor_callsign", "BRAVO")` is always true, so losing the recon unit alone fails the tutorial. `ambush_reports` calls `show_dialog(text, pos)` with the position where the pause flag goes, so that dialog never shows (also in the old game).
- Rhine_Bridge asks for terrain `rhine_bridge` but the file is `Rhine_Bridge.json`: it loads on Windows only.

Carried to later phases:
- Phase 6: the HQ table owns the `Mission`: calls `update(delta)` every frame, starts / pauses the world, shows `triggers.dialog_opened` dialogs (`ScriptDialog.target` names a table item, e.g. "%Radio") and calls `close_dialog()`, and sets `triggers.drawings` / `triggers.counters`. Build the path grids while loading (the first commander plan builds them: about 160 ms on Rhine_Bridge).
- Phase 8: the scenario editor needs the unit control mode and stay-put toggle, and an editor for each side's commander intent and areas.

### Phase 6 findings (2026-12-14)

Decided with the user:
- The table copies the old layout exactly. Typed orders are a fallback beside voice: Enter opens a line under the subtitles, Enter sends it, Esc cancels.
- Minefields: engineers can clear a known field (takes twice as long as laying, 60 s, uses no stores, works from just outside the edge). Engineers spot enemy fields they can see within 300 m of the edge; other units learn of a field only when they hit a mine. Paths avoid every field a side knows of. Scenario authors can place fields (`ScenarioData.minefields`); a defending, delaying or screening commander sends engineers with mine stores to mine the nearest road ahead of their spot. The map marks known fields with a dashed outline, triangles pointing inward and "MINE", blue for own and red for the enemy's. Smoke is not drawn.
- Cloud cover follows the scenario (full cover in rain); the old game always showed full cover.

Old features that did not work:
- Enemy units showed only in the debug overlay; the new map puts an enemy counter where a player unit first sees each enemy (the counter drawer's counters still count for `has_created_counter`).
- Wind speed was read from the wind direction; scenario fog was never applied; scenario pen strokes were drawn offset by the map margin.
- Transcript times used real ticks (now mission time). Briefing sections that overflowed a page never split (now paginated).
- Clicks on document paper only worked through a negative array index; the counter dialog was open (and ate clicks) at start in an early port.
- At 4K the table ran at 5 fps on a 4 GB GPU (MSAA 8x at full resolution); the `Display` service caps the render size and MSAA (25 fps there).

Changed:
- The mission starts paused; the clock runs mission time (the old timer used real time times speed). Closing a script dialog puts the mission back in the clock's state.
- A voice line that produces no audio within 5 s is given up, so the radio is never stuck on air.

Carried to later phases:
- Phase 7: pause menu (A11), music and the old AudioManager's other jobs.
- Phase 8: the scenario editor needs a minefield tool.
- The intel clipboard lists the briefing's intel items (title over text or picture); no scenario has any yet.
- Speech: the Vosk model does not know the place name "wildflecken".

### Phase 7 decisions (2026-12-14)

- Score: each completed objective gives its own `score` from the scenario (the old game gave a flat 100); penalties stay as old: -1 per friendly casualty, -10 per unit lost, -1 per full minute; enemy losses give nothing.
- Outcome is based on score against the scenario's total objective points: SUCCESS at 80 % or more, PARTIAL at 50 % or more, FAILED below (ABORTED when the player quits). SUCCESS and PARTIAL complete the mission and unlock the next one.
- One commendation per debrief, +25 XP to the recipient (the old Assign button could be clicked again and again). Experience stays cosmetic.
- Destroyed campaign units stay in the pool at 0 strength; they can be rebuilt from the replacement pool and cannot be deployed at 0.
- Quick play (main menu SCENARIOS) lists only scenarios that belong to no campaign (none yet); fresh units, nothing saved.
- The pause menu pauses the mission while open; Resume returns to the table clock's setting.
- Briefing board: intel items are pinned at their board positions and open in a zoomable viewer (the old board only showed its title; items were a TODO).
- Resupply and replacements keep the old preview-then-Commit flow; Reset gives back what that unit took.

### Phase 8 decisions (2026-12-14)

- Editors save into `src/data/<kind>/` when run from the project, and into `user://content/<kind>/` in an exported game; `Content` loads both, so player-made scenarios show in quick play.
- The unit editor is a dialog in the scenario editor (as old) and also has its own entry in the main menu's Editor submenu.
- The campaign editor edits missions, their order, map pins, briefing and video links, campaign details (title, description, poster, map background, list order), creates and deletes campaigns, and edits intro-video subtitles.
- Steps: 8a editor framework + terrain editor, 8b scenario editor core, 8c scenario editor dialogs + unit editor + play-test, 8d campaign editor; ponytail review after 8d.

### Phase 8 findings (2026-12-14)

Built:
- Shared framework (`editors/common/`): `EditorDocument` (one undo history per open file, dirty flag), `EditorShell` (New / Open / Save / Save As, unsaved-changes check on exit and window close, toasts, shortcuts), `EditorMapView`, `PropertyForm` (fields from a Resource's properties), `FormDialog`, `ResourceListField`.
- Terrain, scenario, unit and campaign editors, each with its own main-menu entry; the unit editor also opens as a dialog in the scenario editor.
- Scenario editor dialogs: unit, slot, task and trigger settings; weather; briefing (objectives and intel board items, which the old dialog could not edit); custom commands; commanders; scenario settings (deployment points and pools, recruits, ammo pools); a script check that uses the mission's own trigger compiler.
- Commander areas and minefields can be placed and edited on the map (the old editor had no tool for them; they could only be written in JSON).
- Play-test runs a copy of the open scenario without saving it first (the old editor forced a save). The pause menu and debrief go back to the editor with the undo history intact.
- Campaign editor: campaign details, new and delete, mission order, map pins dragged on the campaign map, each mission's intro video and subtitle cues. Missions changed there are saved with the campaign.

Changed on purpose:
- Undo works on whole-scenario snapshots, so every edit (dialogs included) can be undone.
- Renaming a trigger also renames it in custom commands, as one undo step.

### Parity checklist (phase 9, 2026-12-14)

Every item of section 1, with where it lives now. ✅ = in the rewrite and checked (tests and/or a play-through capture); ➖ = dropped on purpose (decision noted).

| # | Status | Where |
|---|---|---|
| A1 | ✅ | `ui/menus/main_menu` (Campaign, Scenarios = quick play, Multiplayer disabled, Editor submenu with all four editors, Settings, Quit; film-grain map; menu music) |
| A2 | ✅ | `ui/menus/campaign_select`, `SaveStore` |
| A3 | ✅ | `ui/menus/mission_select` (pins from `map_position`, unlocks from `CampaignProgress`) |
| A4 | ✅ | `ui/menus/mission_video` (subtitles, hold Space to skip, mouse hides) |
| A5 | ✅ | `ui/menus/briefing` + `ZoomViewer`; FRAG text on the table's briefing clipboard (as old; no scenario has board items yet) |
| A6 | ✅ | `ui/menus/unit_select`, `DeploymentPlan` (roles, search, drag and drop, points, inspector, supply and replacements) |
| A7 | ✅ | `ui/table/loading_screen` |
| A8 | ✅ | `HQTable` (sections B–G) |
| A9 | ✅ | `ui/menus/debrief`, `MissionResult` (scores, casualties, per-unit table, commendation, Retry / Continue) |
| A10 | ➖ | Dead screen not carried over (decision); replacements live in unit selection |
| A11 | ✅ | `ui/menus/pause_menu` (pauses; Resume, Restart, Settings, leave, Exit to Editor in play-test) |
| A12 | ✅ | `ui/menus/settings_menu`, `Display`, `Audio`, `SettingsFile` (rebinds saved) |
| A13 | ✅ | `CampaignSave` + `UnitState`, `CampaignProgress` (template no longer mutated) |
| A14 | ✅ | `MissionObjectives`, `MissionResult`, `MissionRecord` |
| A15 | ✅ | `Session.playtest`, scenario editor Play Test (no forced save) |
| B1 | ✅ | `TableCamera` |
| B2 | ✅ | `TableProp`, `PropHand`, `ReadOverlay` (props as the old table) |
| B3 | ✅ | `TableMap` (baked SubViewport, grid readout) |
| B4 | ✅ | `MapDrawing` |
| B5 | ✅ | `CounterDrawer`, `UnitCounter`, `CounterDialog` |
| B6 | ✅ | `TableDocuments`, `DocumentFace` (intel, transcript, briefing) |
| B7 | ✅ | `TableClock` |
| B8 | ✅ | `TableRadio` (push-to-talk, typed fallback) |
| B9 | ✅ | `RadioSubtitles`, `RadioSuggestions` |
| B10 | ✅ | `MissionDialog`, `ScriptDialog` |
| B11 | ✅ | `SkyController`, `Ambience`, `PostProcess`, `TreeSpawner` |
| C1 | ✅ | `SpeechToText`, `SpeechVocabulary.missing` (startup check; grammar uses spoken forms the model knows; "wildflecken" is still unknown to the model) |
| C2 | ✅ | `RadioGrammar` |
| C3 | ✅ | `OrdersParser`, `OrderExecutor` (all order types, postures real) |
| C4 | ✅ | `CustomCommand`, `RadioNet.custom_command_heard` |
| C5 | ✅ | `PathGrid.Route` ("via roads", "proceed cautiously") |
| C6 | ✅ | `UnitReplies`, `Content.voice_lines()` |
| C7 | ✅ | `UnitReports` |
| C8 | ✅ | `TextToSpeech` |
| C9 | ✅ | `TableRadio` (squelch, static, fading on the Radio bus) |
| D1 | ✅ | `SimWorld` |
| D2 | ✅ | `PathGrid`, `Navigation`, `MovementSystem` |
| D3 | ✅ | `LineOfSight`, `SpottingSystem` |
| D4 | ✅ | `CombatSystem`, `Casualties` (bugs fixed in phase 3) |
| D5 | ✅ | `MoraleSystem` |
| D6 | ✅ | `SupplySystem` |
| D7 | ✅ | `FuelSystem` |
| D8 | ✅ | `ArtillerySystem`, `FireMission` (real damage, smoke, illumination) |
| D9 | ✅ | `EngineerSystem` (mines, demolition, bridges, clearing) |
| D10 | ✅ | `HazardSystem` (lost, bogged, stuck) |
| D11 | ✅ | `Stance`, `CombatSystem` |
| D12 | ✅ | `Mission.ended`, table → debrief |
| E1 | ✅ | `TaskSystem`, `TaskRunner` |
| E2 | ✅ | trigger-synced tasks in `TaskSystem` |
| E3 | ✅ | `Commander` (hold, ambush, delay, attack, screen, flank), `Ambushes`, `FirePlanner`, `MinePlanner` |
| E4 | ✅ | a `Commander` per side for non-playable allies |
| F1 | ✅ | `TriggerSystem` |
| F2 | ✅ | `ScriptProgram`, `ScriptRun` |
| F3 | ✅ | `TriggerApi`, `TriggerQueries` (every old function) |
| G1 | ✅ | `TerrainMap` and `ui/map/layers/` |
| G2 | ✅ | `assets/terrain_brushes/` (12 brushes), `TerrainBrush` |
| G3 | ✅ | `MilSymbol`, `MilSymbolMarks` (modifiers built) |
| H1 | ✅ | `editors/terrain/` |
| H2 | ✅ | `editors/scenario/` (plus commander areas and minefields) |
| H3 | ✅ | `editors/unit/` (own menu entry and inside the scenario editor) |
| H4 | ✅ | `editors/campaign/` (details, new / delete, order, pins, videos, subtitle timing) |
| I1 | ✅ | `Audio`, `UiSounds` |
| I2 | ✅ | `CombatSounds` (artillery out and in, distant combat loop) |
| I3 | ✅ | `Ambience` |
| J1 | ✅ | `DebugMenu` (F3): Log, General (metrics, scene loader), Scene, Save Editor, Mission |
| J2 | ✅ | `MetricsDisplay`, `SimOverlay` (switches in the Scene tab; path-grid view per profile) |
| J3 | ✅ | `FrameProfile` (F12, to the log) |
| J4 | ✅ | `Log` + `EngineLogTap` (engine output captured into the history) |
| J5 | ✅ | the manual test scenes became gdUnit suites under `tests/` (ammo, combat, fuel, symbols, paths, reinforcements, speech) |
| J6 | ✅ / ➖ | subtitle editor → campaign editor's subtitle timer; symbol drawing tool and terrain serializer dropped (decision) |
| J7 | ➖ | unused UI not carried over (assumption in section 5) |
| K | ✅ | all content loads through `Content` with migrations; `vosk_gd` / `piper_gd` kept |

Found and fixed in the pass: stale resource UIDs (radio materials, menu theme, dialog fonts, whiteboard and unit textures); an empty deployment slot logged a false "file not found"; `us_border_probe.json` said its id was `wg_border_probe`.

### Phase 9 decisions (2026-12-14)

- Debug menu rebuilt in full: Log (filters), Scenes (loader), Scene Options (found from nodes' exports), Save Editor, Mission (objective states); plus the metrics display, the sim overlay on the map and the F12 profiler.
- The symbol drawing tool and the terrain serializer are dropped: they wrote the old symbol generator's code and converted old `.tres` terrains, formats that no longer exist.
- The campaign editor gets a video preview to time subtitle cues (play / scrub, set start or end at the playhead, cue shown over the video), like the old subtitle editor.
- Combat audio (I2) is built on `SimEvents`.
- Steps: 9a combat audio, profiler, metrics; 9b debug menu and sim overlay; 9c subtitle video preview; 9d parity pass over every inventory item with play-test captures and a final review. Merging `rewrite` into `main` and removing the legacy worktree wait for the user's go-ahead.

### Phase 7 findings (2026-12-14)

Old features that did not work, now working:
- Debrief: kills were never tracked, casualties never filled in, objective titles showed raw ids, and the score "bonus" multiplied the penalties together. The award list was never filled, so a commendation could never be given (and the old code could repeat it). Now: score rows Objectives / Losses / Time / Total, casualties per side, kills, WIA / KIA and experience per unit, award list of three unit awards, one per debrief, campaigns only.
- Settings: rebinds were never saved; Reset Bindings relied on a missing InputSchema; audio, window mode, vsync and FPS cap only took effect once the settings screen was opened; vsync wrote `project.godot`. Settings now apply at start, rebinds are saved, and push-to-talk, radio typing and the pause menu can be rebound.
- Pause menu did not pause the mission; mission select highlighted the older missions instead of the latest.
- Resupply wrote the pools into the shared scenario resource; Reset restored the pools to what they were when the unit was first selected (undoing other units' commits). Pools now live in the deployment plan, and Reset refunds only that unit.
- Unit selection wrote experience to the shared unit template.

Changed on purpose:
- Content ids follow the file name (`us_border_probe.json` said `wg_border_probe`); a mismatch is logged.
- The default deployment (table run on its own, tests) uses each unit once.
- Only the menu music loop is used (main menu, mission select, quick play); it stops for the video and the table.

Carried to later phases:
- Phase 8: "Back to Editor" in the briefing, pause menu and debrief (play-test) leaves like a quick-play mission until the editor exists. Done in phase 8.

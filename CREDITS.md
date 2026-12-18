# Credits

Everything in the game that we did not make, with its licence and what the licence asks of us.
There is no credits screen yet: when there is, it shows this list. Add a line here whenever
something from outside goes in.

**Licences that ask for credit (show these in the game):** CC BY 4.0, ODbL, OFL fonts, MIT,
Apache 2.0, GPLv3 (also: offer the source). CC0 and public domain ask for nothing, but we list
them anyway so we know where things came from.

## Speech

- **Piper** text to speech, v1.9.2, Open Home Foundation, GPLv3:
  https://github.com/OHF-Voice/piper1-gpl. Runs as its own program (`piper.exe`), built from
  `tools/piper_stream/` (also GPLv3). Shipping it means offering its source. Bundles
  **espeak-ng** (GPLv3), **ONNX Runtime** (MIT, Microsoft), **Python** (PSF licence) and
  **NumPy** (BSD).
- **LibriTTS-R** voices (`en_US-libritts_r-medium`, unit voices), CC BY 4.0: Koizumi et al.,
  "LibriTTS-R", http://www.openslr.org/141/, from LibriVox recordings (public domain).
- **Norman** voice (`en_US-norman-medium`, HQ's voice), MIT, from LibriVox recordings (public
  domain).
- Not usable: voices trained on non-commercial data, e.g. Ryan (RyanSpeech, CC BY-NC-SA); the
  game is to be sold.
- **Vosk** speech recognition, Apache 2.0, Alpha Cephei Inc.: https://alphacephei.com/vosk/;
  model `vosk-model-small-en-us`, Apache 2.0.
- `piper_gd`, `vosk_gd`: our own Godot extensions (`dependencies/`).

## Engine and tools

- **Godot Engine** 4.7, MIT, Juan Linietsky, Ariel Manzur and contributors: https://godotengine.org
  (its licence text must ship with the game).
- **godot-cpp**, MIT. Development only (not shipped): **gdUnit4** (MIT), **Godot AI** (MIT,
  see `src/addons/godot_ai/LICENSE`).

## Map data (in the maps the terrain importer made, e.g. Wildflecken - Sinn Valley)

- Roads, rivers, woods, towns and names: **© OpenStreetMap contributors**, ODbL 1.0:
  https://www.openstreetmap.org/copyright. The game must show "© OpenStreetMap contributors".
- Land cover: **ESA WorldCover 2021** v200, CC BY 4.0: "© ESA WorldCover project 2021 /
  Contains modified Copernicus Sentinel data (2021) processed by ESA WorldCover consortium".
- Elevation: **Terrain Tiles** on AWS (Terrarium), built from SRTM, GMTED, ETOPO1 and other
  sources; attribution as listed at https://github.com/tilezen/joerd/blob/master/docs/attribution.md
- Menu board and campaign maps: **Natural Earth** (public domain) and **OpenHistoricalMap**
  (CC0).

## Fonts (all SIL Open Font License 1.1; licence files beside the fonts)

- DSEG7 Classic, keshikan
- IBM Plex Mono, Sans and Sans Condensed, IBM Corp.
- JetBrains Mono, The JetBrains Mono Project Authors
- League Spartan, The League Spartan Project Authors

## Icons

- **Tabler Icons**, MIT, Paweł Kuna: https://tabler.io/icons

## Music

- John Bartmann, CC0 (`extras/assets/sounds/music/LICENSE.md`): "bad-impact", "blown-wide-worlds",
  "modern-asia", "reckless-dystopia", "wicked-robot". Which of them are
  `mus_gameplay_01` and `mus_main_menu_loop`: to check.

## Sound effects

From Freesound, all CC0. Originals in `extras/assets/sounds/sfx`, made into the game's files by
`tools/audio/make_sfx.py`.

- `sfx_jets_low_pass`: "Fighter Jets overflight - QUADRO", BlueDelta:
  https://freesound.org/people/BlueDelta/sounds/447632/
- `sfx_jet_flyby`: "Jet Plane Flyby", qubodup (asks for a link back):
  https://freesound.org/people/qubodup/sounds/189446/
- `sfx_helicopter_flyby`, `sfx_distant_helicopter`: "UH-1 helicopter", Rmutt:
  https://freesound.org/people/Rmutt/sounds/156906/
- `sfx_distant_siren_air_raid` (the NBC alarm with its breaks cut out): "Siren warning: NBC
  Alarm", Breviceps:
  https://freesound.org/people/Breviceps/sounds/533588/
- `sfx_distant_siren_all_clear`: "Siren warning: All-clear signal", Breviceps:
  https://freesound.org/people/Breviceps/sounds/533589/
- `sfx_distant_emergency_sirens`: "Distant ambulance & fire truck sirens (Germany)", Breviceps:
  https://freesound.org/people/Breviceps/sounds/535776/

## Models and textures

- `forest_leaves_04`: Poly Haven, CC0, https://polyhaven.com/a/forest_leaves_04
- `forrest_ground_01`: Poly Haven, CC0, https://polyhaven.com/a/forrest_ground_01
- `muddy_tracks`: Poly Haven, CC0, https://polyhaven.com/a/muddy_tracks
- `metal_jerrycan_green`: Poly Haven, CC0, https://polyhaven.com/a/metal_jerrycan_green
- `ammo_box`: Poly Haven, CC0, https://polyhaven.com/a/ammo_box
- `old_military_crate`: Poly Haven, CC0, https://polyhaven.com/a/old_military_crate
- `tree_stump_01`: Poly Haven, CC0, https://polyhaven.com/a/tree_stump_01
- `tree_stump_02`: Poly Haven, CC0, https://polyhaven.com/a/tree_stump_02
- `dry_branches_medium_01`: Poly Haven, CC0, https://polyhaven.com/a/dry_branches_medium_01
- `rock_moss_set_01`: Poly Haven, CC0, https://polyhaven.com/a/rock_moss_set_01
- `fern_02`: Poly Haven, CC0, https://polyhaven.com/a/fern_02
- `pine_bark`: Poly Haven, CC0, https://polyhaven.com/a/pine_bark
- `hessian_380`: Poly Haven, CC0, https://polyhaven.com/a/hessian_380
- `rough_linen`: Poly Haven, CC0, https://polyhaven.com/a/rough_linen
- `barrel_03`: Poly Haven, CC0, https://polyhaven.com/a/barrel_03
- `lightbulb_01`: Poly Haven, CC0, https://polyhaven.com/a/lightbulb_01
- `pull_chain_light_socket`: Poly Haven, CC0, https://polyhaven.com/a/pull_chain_light_socket
- `blue_metal_plate`: Poly Haven, CC0, https://polyhaven.com/a/blue_metal_plate
- `plywood`: Poly Haven, CC0, https://polyhaven.com/a/plywood
- `clipboard`: Poly Haven, CC0, https://polyhaven.com/a/clipboard
- `PaintedWood009A`, `PaintedWood009B` (table top): ambientCG, CC0, https://ambientcg.com/a/PaintedWood009A
- `Lantern_01`: Poly Haven, CC0, https://polyhaven.com/a/Lantern_01
- `small_wooden_table_01`: Poly Haven, CC0, https://polyhaven.com/a/small_wooden_table_01
- `plastic_thermos`: Poly Haven, CC0, https://polyhaven.com/a/plastic_thermos
- `cardboard_box_01`: Poly Haven, CC0, https://polyhaven.com/a/cardboard_box_01

## To check: where these came from

- The tent model (`src/assets/models/tent`): bought, royalty-free licence; from which site?
- Sound effects and UI sounds in `src/audio/sfx` and `src/audio/ui`.
- The radio model (`am_1777`), clock and stationery models, the intro video.

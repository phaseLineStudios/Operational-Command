# Editor overhaul

Requested 2026-12-17: the editors broke when the UI moved to the CRT look; the terrain editor
runs slowly; zoom and pan on the editor maps feel slow and off. Also wanted: a real-world terrain
importer, enforced terrain aspect ratios and larger terrains.

## Decisions (asked)

- Largest terrain: 20 km a side (was 10 km).
- Aspect ratio: between 1:2 and 2:1, enforced in the editor and on load.
- Importer: online, inside the terrain editor. Heights from a free global height model, features
  (roads, forest, water, towns) from OpenStreetMap. OSM is today's map, so imports need hand
  cleanup for 1980s settings.
- Look: the CRT theme, tuned for editors (denser layouts, readable small text, no CRT
  distortion over the work area).

## Found (first capture, 2026-12-17)

- The editor map view scales a live [TerrainMap] control tree and draws every layer each frame
  (terrain editor ~49 fps idle with vsync on; the others ~55). The table renders the same map
  once into a texture.
- Forest screens draw as white stars in the editor view (the print shaders expect the table's
  render).
- Zoom jumps by 15 % a step with no easing; pan follows raw mouse motion at the low frame rate.
- Terrain editor: tiny tool row, empty side panels. Scenario editor: the New Scenario dialog stays
  up over an opened scenario and is mostly empty. Unit editor: one long ungrouped form. Campaign
  editor: overlapping mission labels, large empty areas.

## Phases

1. **Map view**: render the sheet once into a texture like the table (sharp copy with mipmaps
   once changes settle), tool previews stay live on top; eased zoom toward the cursor with a
   faster step, pan that follows the cursor exactly, zoom limits from the sheet size. Measure.
2. **Size and shape**: 20 km limit, 1:2 to 2:1 aspect in the settings form and in
   `TerrainData` validation; check render resolution, path grids and load times at 20 km.
3. **Look and layout**: an editor theme variation of the CRT theme; rework each editor's layout
   (terrain, scenario, unit, campaign) and the shared dialogs, so nothing is lost and every
   action is reachable.
4. **Terrain importer**: pick an area (centre, width, height, within the size and shape limits)
   on a shaded-relief world map; fetch heights and OSM features; map them to terrain brushes,
   lines and labels; open the result as a new unsaved terrain.

A ponytail review after each phase.

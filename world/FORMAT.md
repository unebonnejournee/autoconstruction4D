# BABEL World Format v1 — 0.07.00

`megastructure.json` is the game content. Operations are applied in array order; later writes replace earlier cells. Coordinates are XYZW, integer cell centers; spawn/props/NPC centers may be fractional. Bounds inclusive. Y is vertical. Default W interval -2..2. Initial orientation remains 0 (XYZ).

Each operation is `{ "op": "box", "args": [0,0,0,4,0,4,-2,2,1] }`. Arguments follow the existing world_builder.gd signatures:

- box(x1,y1,z1,x2,y2,z2,w1=-2,w2=2,tile_id=1)
- carve(x1,y1,z1,x2,y2,z2,w1=-2,w2=2)
- platform(x1,x2,z1,z2,y,w1=-2,w2=2,tile_id=1)
- pillar(x,z,y1,y2,size=2,w1=-2,w2=2)
- ring_platform(radius,void_radius,y,w1=-2,w2=2)
- ramp(start XYZ,direction XZ,rise,width=3,gentle=true,suspended=false,w1=-2,w2=2)
- buttress(x,y,z,height,direction XZ,w1=-2,w2=2)
- dimensional_ramp(start XYZW,length,width)
- set_tile(position XYZW,id)
- rotate_tile(position XYZW,plane,quarter_turns=1)
- set_parametric_tile(position XYZW,bottom,top): bottom/top are [height,slopeX,slopeZ,slopeW] in quarter units.

Tile IDs: 0 air, 1 cube, 2 half, 3 quarter, 4 ramp, 5 low, 6 high, 7 inverted, 8 suspended, 9 double slope. Plane IDs: 0 XY, 1 XZ, 2 YZ, 3 XW, 4 YW, 5 ZW. Rotations apply to a cell's geometry, not a group. Extrusion is expressed by inclusive W bounds. Props use type 0 lamp, 1 tube, 2 beacon, position, search_radius, orientation. NPC zones use name, center, count, radius. Existing automatic placement behavior is retained.

Required root keys: format (`BABEL-World`), version (1), spawn, respawn_height, operations, props, npc_zones. Name is optional metadata. This is a local trusted authoring format, not a security sandbox. Compiler checks types, bounds and estimated work; invalid files fall back to the historical generator with an explicit error. No live reload. For exported games include `*.json` in non-resource export filters.

Architect's existing snapshot format is unchanged; adapter, object IDs, reusable user-defined groups, group rotation and arbitrary initial orientation are deferred to integration. Existing procedural primitives are reusable now.

Test: open scenes/world_format_test.tscn, F6, read Output. Expected 6/6. F5 launches game. Check console says `BABEL World Format v1 charge`, not fallback. Test geometry, spawn, props, NPCs, sprint, rotations and radius 15.

## Architect bridge (0.08.00)

Additional v1 operation `set_cell_planes(position XYZW, tile_id, planes)` stores exact local convex planes as rows `[nx,ny,nz,nw,distance]` (8–32 rows, nonzero normals, finite values). IDs 1–9 or 100. Intended for trusted editor output, not arbitrary unbounded polyhedra. Existing v1 worlds remain readable; older compilers cannot read this new operation.

Architect: use the BABEL WORLD FORMAT section to import the game world or another World JSON, and export a World JSON. Import replaces the working document and clears undo history; save work first. Original construction instructions remain intact; geometry changes are appended as cell writes and contiguous X runs. Export recompiles and compares the geometry before writing. Native Architect saves retain source World metadata. Imported automatic prop requests and NPC zones are retained as source metadata and shown as approximate markers, not editable individual entities yet. New editor props export as automatic mount requests (radius 1), new actors as one-NPC zones (radius 0); exact placement is not guaranteed. The old F9 preview remains unchanged and does not simulate imported zones/props. Full game testing: back up world/megastructure.json, replace it with exported JSON and press F5, or launch with user argument `--babel-world=/absolute/path.json` after `--`. Default world is unchanged. Large imports and editor rebuilds remain synchronous.

### Placement manuel (0.08.01.2.1)
Les anciennes entrees restent procedurales par defaut. Un prop manuel ajoute
`"placement":"manual"`, `"support":[x,y,z,w]` (entiers), et
`"normal":[nx,ny,nz,nw]` (normale axiale, W=0, Y=1 pour balise,
Y=0 pour lampe/tube). `position` est l'ancrage sur la face; le moteur
calcule le centre du modele a partir de ses dimensions. Pas de recherche
ni de filtre de separation pour ces props. Une zone PNJ manuelle ajoute
`"placement":"manual"`, `count:1`, `radius:0`; `center` est la position
initiale exacte. Les anciennes zones restent procedurales. Les placements
invalides manuels sont signales, non deplaces silencieusement. La simulation
PNJ reprend normalement apres instanciation.

# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project state

"Nightmare in Aldo Bonzi" (project name "Survival Horror Moebiuz"): a first-person survival horror game in **Godot 4.8-stable**, using the **GL Compatibility** renderer, with Web export as a target. It is a playable first demo: menu → narrated intro → walk home along a night street in a residential Buenos Aires neighbourhood → heat food, watch the news, go to bed → woken at 03:30 by a rock through the kitchen window → threatening note → end screen. The player is a police officer working the case on the news. No tests or lint setup.

Forward+ effects (volumetric fog, SSAO, SDFGI) are not available in Compatibility. Code comments are in Spanish. All player-facing text is in English.

## Commands

Godot is not on `PATH`. In PowerShell, from the repository root:

```powershell
$godot = "C:\Users\Moebiuz\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"

& $godot --path . --editor                      # open the editor
& $godot --path .                               # run the game
& $godot --path . --headless --import           # import new or changed assets
& $godot --path . --headless --check-only --script res://path/to/script.gd   # parse-check one script
& $godot --path . --headless --export-release "Web" build/web/index.html    # needs export templates
& $godot --path . --script res://tools/build_night_street.gd                 # regenerate the street
& $godot --path . --script res://tools/build_house_interior.gd               # regenerate the house interior
& $godot --path . --headless --script res://tools/generate_bus.gd            # bus mesh and livery PNG (then --import)
& $godot --path . --headless --script res://tools/generate_textures.gd       # sky, grass and dirt PNGs
& $godot --path . --headless --script res://tools/slice_footsteps.gd         # footstep clips from the long recordings
```

`export_presets.cfg` has one `Web` preset (no thread support, so it runs on GitHub Pages and itch.io). It excludes `tools/` and the unused character packs; a new character model must be taken off its `export_files` exclusion list (or out of `exclude_filter`). Output goes to `build/` (ignored).

## Scenes and flow

- `scenes/main_menu.tscn` (main scene) instances `night_street.tscn` as a live background, freeing its `Player` node before adding it to the tree. The player must stay a direct child named `Player`.
- `scenes/intro_screen.tscn` (typewriter narration) sets `InventoryManager.intro_pending`; the HUD then plays the opening subtitles before revealing the objective.
- `scenes/night_street.tscn` and `scenes/house_interior.tscn` are **generated** by the builders in `tools/`. Change them there and regenerate: edits made in the editor are lost. Models and their colliders are separate nodes.
- `scenes/player.tscn` is a child of both and carries `hud.tscn`, `inventory_ui.tscn` and `pause_menu.tscn`, so those only exist in gameplay. `scenes/options_panel.tscn` is shared with the main menu.
- `scenes/demo_end.tscn` is instanced by the house routine; `scenes/bus_56.tscn` by the street builder.
- Doors (`scripts/door.gd`) use `scripts/scene_transition.gd`: fade, door sound, change scene, move `Player` to a named `Marker3D` (`HomeSpawn` in the street, `SpawnDoor` in the house).

## Autoloads

Reach them with `get_node("/root/...")`, not by global name, so scripts still compile when a `tools/` script loads them.

- `GameSettings` (`game_settings.gd`): sensitivity, brightness, fullscreen, `show_hud`, `film_grain`, `Ambient` / `Footsteps` / `UI` bus volumes; saved to `user://settings.cfg`.
- `UiAudio` (`ui_audio.gd`): menu and foley sounds by key (`play("paper")`); connects itself to every `BaseButton` (meta `ui_sound = "cancel"` for back buttons).
- `InventoryManager` (`inventory_manager.gd`): items (icon, `mesh_scene_path`, `texture_path`), collected map objects, `intro_pending`, `flashlight_on`, `routine_step`. `reset()` on a new game. State that must survive a scene change lives here.
- `PostFx` (`post_fx.gd`): `shaders/psx_postprocess.gdshader` (15-bit dithering, vignette, grain) on canvas layer 0, under all UI.

## Interaction

The player's `InteractRay` (action `interact`, E) detects `Area3D`s on layer 2 that have a `prompt` and `interact(player)`: `door.gd`, `pickup_item.gd` (inventory item; a `Light3D` child flickers until collected), `examinable_note.gd` (opens `note_viewer.gd`, pauses), `story_spot.gd` (routine steps, layer 0 while inactive) and `npc_puppet_idle.gd`. An area must stick out past any `StaticBody3D` around it, or the ray hits the body first.

- UNSTUCK (pause menu) calls `player.unstuck()`, which moves to the nearest free `Marker3D` in the `safe_spots` group; both builders place them (the house ones carry a `room` rect).
- A note with an empty `title` has no header and prompts "Read note". The sheet is `Assets/note_paper_bg.png`.
- A new item needs an icon (`ICONS`), an entry in `MODELS` or a fallback in `item_models.gd`, and a `pickup()` call in the builder. The flashlight's id is `linterna`; F toggles it once collected.
- `inventory_ui.gd` (Tab) is a status screen: police portrait and `ecg_monitor.gd` (FINE / CAUTION / DANGER from `player.health`) plus a 3D item viewer in a `SubViewport`. The HUD health bar is hidden until damage exists.
- `house_routine.gd`: microwave → eat → TV (click-through news with slides) → bed → night event → read the threat (`examinable_note.gd` signal `closed`) → `demo_end.tscn`. The step lives in `InventoryManager.routine_step`; the builder places the `Marker3D`s, the intact and broken window and the kitchen `Debris` under `Routine`.
- The 03:30 wake-up is a fixed-camera shot: `Routine/CornerCamera` plus `Routine/WakeActor` (`wake_actor.gd`, posed procedurally), then back to first person. The nightstand (gun) and wardrobe (clothes) spots are optional, before bed.
- Sound effects beyond the recordings are synthesised WAVs in `Assets/Sounds/` (bus, window, dog, house ambience, drawer, clothes, glass step); loops carry a `smpl` chunk. The bus players live in `bus_56.tscn`; walking on broken glass is the `glass` footstep surface (`Routine/GlassFloor`).
- `set_frozen()` on the player takes control away (and blocks the inventory) during scripted moments. During long ones the routine also disables `PauseMenu`, which otherwise pauses on Web when the cursor is released.
- `hud.gd` has the scripted-scene helpers: `think()`, `say()` (stays until replaced), `fade()`, `show_title()`.
- Pickups, and notes with `glint = true`, get the Silent Hill sparkle (`glint.gd`).

The main menu title is two textures, `Assets/title_logo.png` and `title_glow.png` (additive, animated in `main_menu.gd`).

## World

- The street builder: lot lists `LEFT` / `RIGHT` (`house`, `block`, `park`, `vacant`, `plaza_open`, `plaza_lit`, `lot_closed`), street lamps from `LAMPS`, the walkable roundabout at the -Z end (`roundabout()`, centre `CIRCLE`), the road continuing past +Z (`BEYOND`, not walkable), `party_walls()` closing open lots. Many URBAN `.glb` files have large origin offsets: `place()` positions a model by the centre of its base.
- Neighbourhood details are data in the builder: `DRIVEWAYS` (side, z, parked car) drives the slabs, the nose-in cars, the garage gates and the skipped kerb trees; house styles, gabled tile roofs and low front fences come from `house()` / `ring_houses()`. The player's house (number 1578, a plate on the facade) is the last lot on the right, set back `HOME_SETBACK` behind a low iron fence with an open gate (`home_front()`); `home_arrival.gd` says "Finally home..." once.
- The roundabout radii (`ROAD_RADIUS`, `ISLAND_RADIUS`, `RING_RADIUS`) and `BUS_RADIUS` go together: the bus is 10.5 m long, so check that its corners stay between both curbs after changing any of them.
- Closing that notice the first time forces the player to look at the arriving bus (`player.watch()`, called from `bus_56.gd`); `arrive_speed` / `arrive_braking` / `arrive_run` are tuned so it stops within that shot.
- Until that notice is read and closed, `SidewalkBarrier` (`sidewalk_barrier.gd`, invisible walls from `sidewalk_barrier()` in the builder) keeps the player on the spawn sidewalk, between z = 62 and just past the pole.
- The bus does not exist until the player reads `WarningNotice` on the utility pole at `NOTICE_Z` (`trigger_path`, signal `opened`): it then drives in, brakes ahead of the player and starts stalking. `InventoryManager.bus_summoned` keeps it on the street after a scene change.
- Trees get random proportions, crown height and a `tint` from `TINTS`; temperate species only.
- The bus is a single instance following the `BusPath` `Path3D` (down, round the roundabout, back). `bus_56.gd` writes its whole `transform` at once: with `sync_to_physics`, setting position and rotation separately loses one. In the street it runs as `stalker` (approach, wait, follow while unwatched, flee when seen); `main_menu.gd` turns that off. Its body and livery come from `tools/generate_bus.gd`.
- NPCs: `npc_puppet_idle.gd` (seated Carlos) and `npc_hooded_walker.gd` pose the Mixamo skeletons of `Characters_psx_1.2/.../Rig` procedurally; `dog_idle.gd` animates a dog built from primitives in the builder. Low frame rates are intentional.
- Player: stamina (no HUD bar; exhaustion forces walking and a panting camera), head bob shared with footsteps, breathing sway and roll, flashlight with lag.
- Footsteps: `GroundRay` reads the `surface` metadata (`grass`, `metal`, `wood`; none means stone) of the body below. New walkable surfaces need it (builder: `surface()`). Thin slabs flush with the ground use `underfoot()`: physics layer 3, seen by `GroundRay` but not by the player's body.
- Ground layers over the base sidewalk use `GRASS_Y` / `SLAB_Y`; the grass verge (`verge()`) is cut around every path and driveway. The street sets `PsxMaterials.ground_snap = false` so those layers do not flicker.

## Rendering

- `psx_materials.gd` (node `PsxMaterials`) replaces every `BaseMaterial3D` under its parent with the PSX shader at runtime, so the editor viewport does not show the final look. Unshaded materials are skipped. Meshes under `Road` and `Ground` get almost no affine warping; `floor_height` / `ceiling_height` darken walls.
- Shaders: `psx_retro.gdshader` and `psx_retro_double_sided.gdshader` (both include `psx_retro.gdshaderinc`), `bus_livery.gdshader`, `psx_postprocess.gdshader`, `tv_static.gdshader` (snow, or a news slide from `Assets/tv_slides/`; 320×240 VHS-style, nearest).
- `halo.gd` (additive billboards) and `blob_shadow.gd` (contact shadows) fake effects Compatibility lacks. `max_lights_per_object` is raised to 12.
- Fog is the built-in `Environment` fog. The shaders must not add their own.
- The moon appears in two places that must agree: the sky texture (`generate_textures.gd`) and the `Moon` light (street builder).
- Tree crowns are raised above head height by `foliage.gd` (`clearance`), which also assigns textures to the FBX files that import without them. Meshes under `Vegetation` dither out close to the camera.
- Meshes picked out of the sample FBXs are saved by the builders to `models/extracted/` (generated; do not edit).

## Art direction

`Referencias/` (excluded from import) holds the visual targets: PS1-style low-poly 3D, night, fog, small pools of light, grain. Look at these images before doing lighting or shader work. Their third-person framing no longer applies.

## Assets

`Assets/` holds third-party packs, each in its own folder, often with a doubled directory level (`Assets/URBAN/URBAN/...`). Paths are case-sensitive in exports: the folder is `Assets`, not `assets`.

- `Assets nuevos` (with a space): `Street Furniture` (FBX without linked textures, oversized; the `Сardboard` folder starts with a Cyrillic С), `Trailer_Park` (sample FBXs with many pieces, including bathroom fixtures) and `Objects_Interior(Village)_Demo`.
- `Characters_*`: `.fbx`, some rigged and unrigged copies under the same names (`Rig/` vs `No-Rig/`). Only `Characters_psx_1.2/.../Rig` is used.
- `Sounds`: recordings and synthesised effects; `Sounds/footsteps/` holds generated clips. Check each freesound file's licence before publishing.
- `URBAN` (use the `.glb`), `PSX_Style_Cars_by_GGBot_(August2023)`, `tree_pack_1.1`, `colectivo_56`.

`.fbx` files are imported with the external FBX2glTF tool (`fbx/importer=1` in their `.import`), whose path is set in Editor Settings; without it, new or changed FBX files fail to import. `.blend` import is disabled in `project.godot`.

Commit the `.import` and `.uid` files; `.godot/` is ignored. Text files use LF line endings (`.gitattributes`).

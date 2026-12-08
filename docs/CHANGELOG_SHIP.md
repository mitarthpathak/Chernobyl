# Ship changelog

Branch fix/ship-ready, based on 25fdf4b. Verification uses Godot 4.7.2 stable. The cloud machine has a 4-core CPU quota, 16 GiB RAM limit and software graphics.

## Changes

| Area | Change | Files |
| --- | --- | --- |
| Renderer compatibility | Load fog volumes, Forward+ antialiasing and skin scattering only on supported renderers. Compatibility keeps distance fog, bilinear upscaling and the Mill's light shafts. | graphics_quality.gd, graphics_extras.gd, character_look.gd, main.gd, lighting_presets.gd, town.gd, mill_interior.gd, house_daylight.gd, world_surround.gd |
| Quality tiers | Add Medium and Ultra to the existing menus and F1 cycle. Medium targets integrated graphics with headroom. Ultra increases directional shadow and volumetric fog resolution and MSAA on Forward+. | graphics_quality.gd, graphics_extras.gd, main.gd, town.gd, lighting_presets.gd, feel_menu.gd, dev_mode.gd, game/README.md |
| Software Town | Skip SDFGI on Vulkan CPU devices. Low bypasses the street-shadow sort, and frozen daylight reuses the solar angle result. | main.gd, town.gd, house_daylight.gd |
| Startup and settings | Clamp finite saved values, fall back for invalid types, fit the window inside usable screen bounds, and exit cleanly when a world fails to load. | build_flavor.gd, display_mode.gd, feel/game_feel.gd, lighting_presets.gd, main.gd |
| Generated textures | Publish generated cache entries atomically. Respect normal-map and grayscale size and atlas alpha mode in cache keys. Handle texture decompression failure. | gen_cache.gd, world/photo_textures.gd |
| Clean import | Correct JPEG filename extensions and re-point duplicate hair and eyelash references to the existing extracted textures. The seven FBX files remain LFS objects. | game/assets/character/character.fbx, fire.fbx, idle.fbx, jump.fbx, rifle_aim.fbx, run.fbx, walk.fbx |
| Stamina check | Wait for exhaustion and physics braking before measuring walking speed. On origin/main the House check sampled 3.00 m/s mid-brake. The corrected check measures 1.60 m/s in both worlds. | feel/game_feel.gd |
| Visual review | Inventory all 438 existing images and document observed concerns, mitigations and visual checks. | SHIP_AUDIT.md |

## Measurements

Peak RAM is maximum process RSS. Startup samples use the same headless town launch at Low with separate caches. Times are individual wall-clock samples on shared hardware.

| Measurement | Before | After |
| --- | --- | --- |
| Incremental import, wall time / peak RSS | 6.91 s / 766 MiB | 7.85 s / 766 MiB |
| Headless town launch, wall time / peak RSS | 21.66 s / 1,235 MiB | 23.83 s / 1,241 MiB |
| Town scene census | 161 collision bodies, 156 retained meshes, 952 MultiMeshes for 4,644 instances, 9 street lights | Same counts |
| Cold import of all seven character FBXs | 196 engine errors | 0, with matching rig, animation, base character mesh and material fingerprints |
| Full project cold import | — | 96.25 s / 1,413 MiB and 0 errors |

In these samples, incremental peak RSS stayed at 766 MiB and the timed Town run used 6 MiB more. GPU draw calls, live Vulkan peak RAM, shader stutter and picture quality remain unmeasured. Those checks are listed in [SHIP_AUDIT.md](SHIP_AUDIT.md).

## Verification

| Self-test | Result | Elapsed | Passing checks |
| --- | --- | --- | --- |
| house | PASS | 18 s | 5 |
| town | PASS | 193 s | 21 |
| mill | PASS | 55 s | 7 |
| wing | PASS | 57 s | 2 |
| door | PASS | 65 s | 3 |
| switch | PASS | 27 s | 10 |
| prop | PASS | 567 s | 2 |
| physics | PASS | 51 s | 4 |
| feel | PASS | 21 s | 8 |
| gfx | PASS | 13 s | 6 |
| look | PASS | 112 s | 3 |
| stability | PASS | 355 s | 12 |

- A cold Godot project import completed with zero errors.
- The 03:00 Foggy preset check matched all 68 reference values.
- House and Feel passed on freshly imported character assets. Feel passed in both worlds after the timing fix.
- Forward+ and Compatibility passed the headless graphics checks. The Compatibility check also passed on the cold-imported project.
- A separate headless launch accepted malformed typed settings and checked the expected fallbacks.

## Remaining release checks

Use the manual list in [SHIP_AUDIT.md](SHIP_AUDIT.md) for in-game lighting and layout, camera and fullscreen behavior, shader stutter, draw calls and peak RAM under software Vulkan.

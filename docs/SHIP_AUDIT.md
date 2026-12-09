# Ship audit

Review base 25fdf4b on origin/main. The inventory covers all 438 PNG and JPG files in the requested game screenshot and source-render folders. These stills come from multiple revisions. Each row records what is visible in that image and links to the implementation to check. Flicker, LOD transitions, changing exposure, collision and occlusion require a live walkthrough.

The Art Bible places Chernobyl in a late-1990s northeastern US mill town. The graphics settings preserve the existing palette, architecture, fog and time-of-day presets.

## Code and runtime findings

| Issue | Severity | Source | Status |
| --- | --- | --- | --- |
| Compatibility loaded fog shaders and requested Forward+ antialiasing and skin settings. | High | graphics_extras.gd, graphics_quality.gd, main.gd, character_look.gd | Fixed. Both renderer configurations pass headless graphics checks. A graphical Compatibility session is pending. |
| Graphics selection was binary throughout the menus, Town, House and Mill. | Medium | graphics_quality.gd, main.gd, lighting_presets.gd, feel_menu.gd, dev_mode.gd | Fixed. Low and High remain existing build defaults. Medium and Ultra are selectable and persisted. |
| Vulkan CPU Town allocated High SDFGI resources in shared system RAM. | High | main.gd set_quality | Mitigated. Town skips SDFGI on CPU adapters, including the Mill environment's inherited setting. Real Vulkan RAM and picture quality still need measurement. |
| Config values could carry the wrong type or a non-finite number. | Medium | build_flavor.gd, game_feel.gd, lighting_presets.gd | Fixed. Malformed typed values were exercised headlessly. Syntax errors use the existing load-error fallback. |
| Window sizing assumed a usable screen and left the initial window oversized on small displays. | Medium | display_mode.gd apply | Fixed in code. Fullscreen, monitor changes and resizing need desktop verification. |
| A failed packed-world load could dereference null after the loading screen started. | High | main.gd _ready | Fixed. Startup reports the world path and exits with failure. |
| The House stamina test sampled speed before braking finished after exhaustion. | Medium | game_feel.gd _self_test | Fixed test timing. Reproduced on origin/main. Corrected check reaches 1.60 m/s on fresh imports in House and Town. |
| Concurrent reads could see a generated texture during its save. Cache keys could group different sizes or alpha modes. | Medium | gen_cache.gd, photo_textures.gd | Fixed. Entries publish via rename and keys distinguish variants. |
| Shadow selection sorted lights when Low allowed no street shadows. Daylight recomputed the solar angle with the clock frozen. | Low | town.gd, house_daylight.gd | Fixed. Low skips sorting and frozen daylight reuses its result. |
| A cold import logged 196 character FBX image errors. | High | game/assets/character/*.fbx | Fixed. Corrected image filename metadata and duplicate hair and eyelash paths. All seven reimported rig and animation fingerprints match the baseline. |
| LightmapGI resources have no baked light data. New bakes and occluders affect transitions and changing preset lighting. | Medium | game/world.tscn, game/world_town.tscn, game/README.md | Open for GPU and editor validation. |
| Static batches and MultiMeshes already cover repeated clutter, forest and mill props. | Medium | town.gd, world_surround.gd, mill_props.gd, game/project.godot | Open for live profiling before additional geometry merges, occlusion or precompilation changes. |

## Manual release checks

- Walk House and Mill on all four tiers at dawn, midday and night. Check exposure, fog, bounce and light leaks while crossing the front door, dock, fire door and mill wing.
- Check roof-wall joins, porch steps, the dock opening, road markings, fence posts, vegetation and hospital windows while moving. Look for z-fighting, shadow movement, texture repeats, LOD pops and floating props.
- Test ADS, flashlight placement and camera swaps near walls, doors and stairs. Test pause, settings, resize, monitor changes, fullscreen and Alt+Enter with real input.
- Profile Town startup, stutter, draw calls, texture memory and peak RAM on a GPU and on software Vulkan. Compare the Compatibility and Forward+ fog paths.
- Validate LightmapGI or occluder experiments across all preset transitions and accessible interiors before taking them into a build.

## Image inventory

“None apparent” means no actionable defect stood out at the reviewed scale. Design plans, build stages and isolated asset views are labelled as reference material.


### game/screenshots

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [bedroom_high.png](../game/screenshots/bedroom_high.png) | Fixtures read, but much of the stair or bedroom loses detail. | Medium | [world.tscn line 100](../game/world.tscn#L100), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Open for a night walkthrough. Daylight has an upstream fix. |
| [bedroom_low.png](../game/screenshots/bedroom_low.png) | Fixtures read, but much of the stair or bedroom loses detail. | Medium | [world.tscn line 100](../game/world.tscn#L100), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Open for a night walkthrough. Daylight has an upstream fix. |
| [character_aim_front.png](../game/screenshots/character_aim_front.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_aim_hands_left.png](../game/screenshots/character_aim_hands_left.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_aim_hands_right.png](../game/screenshots/character_aim_hands_right.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_aim_hands_top.png](../game/screenshots/character_aim_hands_top.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_aim_hands_under.png](../game/screenshots/character_aim_hands_under.png) | The support hand and fore-end overlap in this angle. Penetration is unconfirmed. | Low | [character.gd line 354](../game/scripts/character.gd#L354) | Open for close-up animation verification. |
| [character_aim_side.png](../game/screenshots/character_aim_side.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_fire_front.png](../game/screenshots/character_fire_front.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_fire_hands_left.png](../game/screenshots/character_fire_hands_left.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_fire_hands_right.png](../game/screenshots/character_fire_hands_right.png) | The support hand and fore-end overlap in this angle. Penetration is unconfirmed. | Low | [character.gd line 354](../game/scripts/character.gd#L354) | Open for close-up animation verification. |
| [character_fire_hands_top.png](../game/screenshots/character_fire_hands_top.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_fire_hands_under.png](../game/screenshots/character_fire_hands_under.png) | The support hand and fore-end overlap in this angle. Penetration is unconfirmed. | Low | [character.gd line 354](../game/scripts/character.gd#L354) | Open for close-up animation verification. |
| [character_fire_side.png](../game/screenshots/character_fire_side.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_idle_front.png](../game/screenshots/character_idle_front.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_idle_hands_left.png](../game/screenshots/character_idle_hands_left.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_idle_hands_right.png](../game/screenshots/character_idle_hands_right.png) | The support hand and fore-end overlap in this angle. Penetration is unconfirmed. | Low | [character.gd line 354](../game/scripts/character.gd#L354) | Open for close-up animation verification. |
| [character_idle_hands_top.png](../game/screenshots/character_idle_hands_top.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_idle_hands_under.png](../game/screenshots/character_idle_hands_under.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_idle_side.png](../game/screenshots/character_idle_side.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_jump_front.png](../game/screenshots/character_jump_front.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_jump_hands_left.png](../game/screenshots/character_jump_hands_left.png) | The hand-test crop cuts off the grip or most of the pose. | Low | [character_check.gd line 97](../game/tools/character_check.gd#L97) | Open for replacement diagnostic captures. |
| [character_jump_hands_right.png](../game/screenshots/character_jump_hands_right.png) | The support hand and fore-end overlap in this angle. Penetration is unconfirmed. | Low | [character.gd line 354](../game/scripts/character.gd#L354) | Open for close-up animation verification. |
| [character_jump_hands_top.png](../game/screenshots/character_jump_hands_top.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_jump_hands_under.png](../game/screenshots/character_jump_hands_under.png) | The hand-test crop cuts off the grip or most of the pose. | Low | [character_check.gd line 97](../game/tools/character_check.gd#L97) | Open for replacement diagnostic captures. |
| [character_jump_side.png](../game/screenshots/character_jump_side.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_run_front.png](../game/screenshots/character_run_front.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_run_hands_left.png](../game/screenshots/character_run_hands_left.png) | The support hand and fore-end overlap in this angle. Penetration is unconfirmed. | Low | [character.gd line 354](../game/scripts/character.gd#L354) | Open for close-up animation verification. |
| [character_run_hands_right.png](../game/screenshots/character_run_hands_right.png) | The support hand and fore-end overlap in this angle. Penetration is unconfirmed. | Low | [character.gd line 354](../game/scripts/character.gd#L354) | Open for close-up animation verification. |
| [character_run_hands_top.png](../game/screenshots/character_run_hands_top.png) | The support hand and fore-end overlap in this angle. Penetration is unconfirmed. | Low | [character.gd line 354](../game/scripts/character.gd#L354) | Open for close-up animation verification. |
| [character_run_hands_under.png](../game/screenshots/character_run_hands_under.png) | The support hand and fore-end overlap in this angle. Penetration is unconfirmed. | Low | [character.gd line 354](../game/scripts/character.gd#L354) | Open for close-up animation verification. |
| [character_run_side.png](../game/screenshots/character_run_side.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_walk_front.png](../game/screenshots/character_walk_front.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [character_walk_hands_left.png](../game/screenshots/character_walk_hands_left.png) | The hand-test crop cuts off the grip or most of the pose. | Low | [character_check.gd line 97](../game/tools/character_check.gd#L97) | Open for replacement diagnostic captures. |
| [character_walk_hands_right.png](../game/screenshots/character_walk_hands_right.png) | The support hand and fore-end overlap in this angle. Penetration is unconfirmed. | Low | [character.gd line 354](../game/scripts/character.gd#L354) | Open for close-up animation verification. |
| [character_walk_hands_top.png](../game/screenshots/character_walk_hands_top.png) | The support hand and fore-end overlap in this angle. Penetration is unconfirmed. | Low | [character.gd line 354](../game/scripts/character.gd#L354) | Open for close-up animation verification. |
| [character_walk_hands_under.png](../game/screenshots/character_walk_hands_under.png) | The hand-test crop cuts off the grip or most of the pose. | Low | [character_check.gd line 97](../game/tools/character_check.gd#L97) | Open for replacement diagnostic captures. |
| [character_walk_side.png](../game/screenshots/character_walk_side.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [check_rifle_aim.png](../game/screenshots/check_rifle_aim.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [check_rifle_fire.png](../game/screenshots/check_rifle_fire.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [check_rifle_idle.png](../game/screenshots/check_rifle_idle.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [check_rifle_jump.png](../game/screenshots/check_rifle_jump.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [check_rifle_run.png](../game/screenshots/check_rifle_run.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |
| [check_rifle_walk.png](../game/screenshots/check_rifle_walk.png) | None apparent in the still. Grip contact and motion require in-game verification. | — | Character test pose | Reviewed. |

### game/screenshots/feel

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [controls.png](../game/screenshots/feel/controls.png) | None apparent at review scale. | — | — | Reviewed. |
| [pause.png](../game/screenshots/feel/pause.png) | None apparent at review scale. | — | — | Reviewed. |
| [place_card.png](../game/screenshots/feel/place_card.png) | None apparent at review scale. | — | — | Reviewed. |
| [settings.png](../game/screenshots/feel/settings.png) | None apparent at review scale. | — | — | Reviewed. |
| [shot.png](../game/screenshots/feel/shot.png) | None apparent at review scale. | — | — | Reviewed. |
| [title.png](../game/screenshots/feel/title.png) | The archived title card uses Halden Ridge. | Low | [feel_menu.gd line 14](../game/scripts/feel/feel_menu.gd#L14) | Current source uses Chernobyl. |

### game/screenshots/graphics

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [breath_high.png](../game/screenshots/graphics/breath_high.png) | Breath fog occupies the centre of a first-person view. | Low | [graphics_extras.gd line 493](../game/scripts/graphics/graphics_extras.gd#L493) | Fixed upstream by disabling breath fog. |
| [corner_web_high.png](../game/screenshots/graphics/corner_web_high.png) | None apparent at review scale. | — | — | Reviewed. |
| [hall_torch_high.png](../game/screenshots/graphics/hall_torch_high.png) | Fixtures read, but much of the stair or bedroom loses detail. | Medium | [world.tscn line 100](../game/world.tscn#L100), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Open for a night walkthrough. Daylight has an upstream fix. |
| [living_tv_high.png](../game/screenshots/graphics/living_tv_high.png) | The TV area shows a bright rectangle around the screen. | Low | [graphics_extras.gd line 350](../game/scripts/graphics/graphics_extras.gd#L350) | Fixed upstream. Confirm the bezel in game. |
| [mill_road_mist_high.png](../game/screenshots/graphics/mill_road_mist_high.png) | None apparent at review scale. | — | — | Reviewed. |
| [street_mist_high.png](../game/screenshots/graphics/street_mist_high.png) | None apparent at review scale. | — | — | Reviewed. |

### game/screenshots

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [hallway_high.png](../game/screenshots/hallway_high.png) | Fixtures read, but much of the stair or bedroom loses detail. | Medium | [world.tscn line 100](../game/world.tscn#L100), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Open for a night walkthrough. Daylight has an upstream fix. |
| [hallway_low.png](../game/screenshots/hallway_low.png) | None apparent at review scale. | — | — | Reviewed. |

### game/screenshots/mill

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [boiler_high.png](../game/screenshots/mill/boiler_high.png) | None apparent at review scale. | — | — | Reviewed. |
| [collapse_high.png](../game/screenshots/mill/collapse_high.png) | None apparent at review scale. | — | — | Reviewed. |

### game/screenshots/mill/dawn

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [town_mill_breach.png](../game/screenshots/mill/dawn/town_mill_breach.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_checkpoint.png](../game/screenshots/mill/dawn/town_mill_checkpoint.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_facade.png](../game/screenshots/mill/dawn/town_mill_facade.png) | Fog obscures the gate text or dock façade before the player reaches it. | Low | [town.gd line 453](../game/scripts/town.gd#L453), [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for approach and fog-distance verification. Distant silhouette is intentional. |
| [town_mill_gate.png](../game/screenshots/mill/dawn/town_mill_gate.png) | Fog obscures the gate text or dock façade before the player reaches it. | Low | [town.gd line 453](../game/scripts/town.gd#L453), [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for approach and fog-distance verification. Distant silhouette is intentional. |
| [town_mill_road_back.png](../game/screenshots/mill/dawn/town_mill_road_back.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_road_mid.png](../game/screenshots/mill/dawn/town_mill_road_mid.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_sign.png](../game/screenshots/mill/dawn/town_mill_sign.png) | Fog obscures the gate text or dock façade before the player reaches it. | Low | [town.gd line 453](../game/scripts/town.gd#L453), [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for approach and fog-distance verification. Distant silhouette is intentional. |
| [town_mill_yard.png](../game/screenshots/mill/dawn/town_mill_yard.png) | Fog obscures the gate text or dock façade before the player reaches it. | Low | [town.gd line 453](../game/scripts/town.gd#L453), [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for approach and fog-distance verification. Distant silhouette is intentional. |

### game/screenshots/mill/day

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [town_mill_breach.png](../game/screenshots/mill/day/town_mill_breach.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_checkpoint.png](../game/screenshots/mill/day/town_mill_checkpoint.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_facade.png](../game/screenshots/mill/day/town_mill_facade.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_gate.png](../game/screenshots/mill/day/town_mill_gate.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_road_back.png](../game/screenshots/mill/day/town_mill_road_back.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_road_mid.png](../game/screenshots/mill/day/town_mill_road_mid.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_sign.png](../game/screenshots/mill/day/town_mill_sign.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_yard.png](../game/screenshots/mill/day/town_mill_yard.png) | None apparent at review scale. | — | — | Reviewed. |

### game/screenshots/mill

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [dock_high.png](../game/screenshots/mill/dock_high.png) | The approach or floor detail is hard to read outside the flashlight beam. Luma below 16 in 96% of pixels. | Medium | [mill_interior.gd line 790](../game/scripts/mill/mill_interior.gd#L790) | Open for brightness and adaptation verification at player eye height. |
| [doorway_high.png](../game/screenshots/mill/doorway_high.png) | The approach or floor detail is hard to read outside the flashlight beam. Luma below 16 in 80% of pixels. | Medium | [mill_interior.gd line 790](../game/scripts/mill/mill_interior.gd#L790) | Open for brightness and adaptation verification at player eye height. |
| [lineup_high.png](../game/screenshots/mill/lineup_high.png) | None apparent at review scale. | — | — | Reviewed. |

### game/screenshots/mill/night

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [town_mill_breach.png](../game/screenshots/mill/night/town_mill_breach.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_checkpoint.png](../game/screenshots/mill/night/town_mill_checkpoint.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_facade.png](../game/screenshots/mill/night/town_mill_facade.png) | Fog obscures the gate text or dock façade before the player reaches it. | Low | [town.gd line 453](../game/scripts/town.gd#L453), [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for approach and fog-distance verification. Distant silhouette is intentional. |
| [town_mill_gate.png](../game/screenshots/mill/night/town_mill_gate.png) | Fog obscures the gate text or dock façade before the player reaches it. | Low | [town.gd line 453](../game/scripts/town.gd#L453), [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for approach and fog-distance verification. Distant silhouette is intentional. |
| [town_mill_road_back.png](../game/screenshots/mill/night/town_mill_road_back.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_road_mid.png](../game/screenshots/mill/night/town_mill_road_mid.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_sign.png](../game/screenshots/mill/night/town_mill_sign.png) | Fog obscures the gate text or dock façade before the player reaches it. | Low | [town.gd line 453](../game/scripts/town.gd#L453), [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for approach and fog-distance verification. Distant silhouette is intentional. |
| [town_mill_yard.png](../game/screenshots/mill/night/town_mill_yard.png) | Fog obscures the gate text or dock façade before the player reaches it. | Low | [town.gd line 453](../game/scripts/town.gd#L453), [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for approach and fog-distance verification. Distant silhouette is intentional. |

### game/screenshots/mill

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [office_high.png](../game/screenshots/mill/office_high.png) | The approach or floor detail is hard to read outside the flashlight beam. Luma below 16 in 85% of pixels. | Medium | [mill_interior.gd line 790](../game/scripts/mill/mill_interior.gd#L790) | Open for brightness and adaptation verification at player eye height. |
| [receiving_high.png](../game/screenshots/mill/receiving_high.png) | The dock brick and beam read, but the deep bay is faint. | Low | [mill_interior.gd line 912](../game/scripts/mill/mill_interior.gd#L912) | Open for checking light and wall flicker in motion. |
| [spinning_hall_high.png](../game/screenshots/mill/spinning_hall_high.png) | The roof opening dominates the frame. High and Low shafts differ sharply in contrast. | Low | [mill_interior.gd line 878](../game/scripts/mill/mill_interior.gd#L878), [mill_interior.gd line 912](../game/scripts/mill/mill_interior.gd#L912) | Open for live Low/High comparison. Shaft fallback retained. |
| [spinning_up_high.png](../game/screenshots/mill/spinning_up_high.png) | The roof opening dominates the frame. High and Low shafts differ sharply in contrast. | Low | [mill_interior.gd line 878](../game/scripts/mill/mill_interior.gd#L878), [mill_interior.gd line 912](../game/scripts/mill/mill_interior.gd#L912) | Open for live Low/High comparison. Shaft fallback retained. |
| [spinning_up_low.png](../game/screenshots/mill/spinning_up_low.png) | The roof opening dominates the frame. High and Low shafts differ sharply in contrast. | Low | [mill_interior.gd line 878](../game/scripts/mill/mill_interior.gd#L878), [mill_interior.gd line 912](../game/scripts/mill/mill_interior.gd#L912) | Open for live Low/High comparison. Shaft fallback retained. |
| [weaving_high.png](../game/screenshots/mill/weaving_high.png) | The approach or floor detail is hard to read outside the flashlight beam. Luma below 16 in 61% of pixels. | Medium | [mill_interior.gd line 790](../game/scripts/mill/mill_interior.gd#L790) | Open for brightness and adaptation verification at player eye height. |
| [weaving_wide_low.png](../game/screenshots/mill/weaving_wide_low.png) | The approach or floor detail is hard to read outside the flashlight beam. Luma below 16 in 54% of pixels. | Medium | [mill_interior.gd line 790](../game/scripts/mill/mill_interior.gd#L790) | Open for brightness and adaptation verification at player eye height. |

### game/screenshots

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [player_town_aim_strafe.png](../game/screenshots/player_town_aim_strafe.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_cam_turn.png](../game/screenshots/player_town_cam_turn.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_cam_turn_aim.png](../game/screenshots/player_town_cam_turn_aim.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_diag_wa.png](../game/screenshots/player_town_diag_wa.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_diag_wd.png](../game/screenshots/player_town_diag_wd.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_fp_aim.png](../game/screenshots/player_town_fp_aim.png) | The sight covers much of the centre and overlaps nearby geometry in the upward view. | Medium | [graphics_extras.gd line 570](../game/scripts/graphics/graphics_extras.gd#L570) | Open for ADS near-plane and wall clearance verification. |
| [player_town_fp_look_up.png](../game/screenshots/player_town_fp_look_up.png) | The sight covers much of the centre and overlaps nearby geometry in the upward view. | Medium | [graphics_extras.gd line 570](../game/scripts/graphics/graphics_extras.gd#L570) | Open for ADS near-plane and wall clearance verification. |
| [player_town_fp_porch.png](../game/screenshots/player_town_fp_porch.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_fp_walk.png](../game/screenshots/player_town_fp_walk.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_junction.png](../game/screenshots/player_town_junction.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_porch.png](../game/screenshots/player_town_porch.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_run.png](../game/screenshots/player_town_run.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_street_aim.png](../game/screenshots/player_town_street_aim.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_street_walk.png](../game/screenshots/player_town_street_walk.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_walk_back.png](../game/screenshots/player_town_walk_back.png) | None apparent at review scale. | — | — | Reviewed. |
| [player_town_walk_left.png](../game/screenshots/player_town_walk_left.png) | None apparent at review scale. | — | — | Reviewed. |
| [porch_high.png](../game/screenshots/porch_high.png) | High sky bounce makes the porch brighter and cooler than Low. | Medium | [lighting_presets.gd line 706](../game/scripts/lighting_presets.gd#L706) | Open for review. 03:00 Foggy keeps the original High sky bounce. |
| [porch_low.png](../game/screenshots/porch_low.png) | None apparent at review scale. | — | — | Reviewed. |

### game/screenshots/presets

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [contact_sheet.jpg](../game/screenshots/presets/contact_sheet.jpg) | Archived comparison sheet. Preset differences are recorded where visible in its source frames. | — | Comparison reference | Reviewed. |
| [hallway_dusk_high.png](../game/screenshots/presets/hallway_dusk_high.png) | Fixtures read, but much of the stair or bedroom loses detail. | Medium | [world.tscn line 100](../game/world.tscn#L100), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Open for a night walkthrough. Daylight has an upstream fix. |
| [hallway_dusk_low.png](../game/screenshots/presets/hallway_dusk_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [hallway_foggy_day_high.png](../game/screenshots/presets/hallway_foggy_day_high.png) | Fog or ambient fill makes the interior or threshold flat relative to the exterior. | Medium | [town.gd line 481](../game/scripts/town.gd#L481), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Upstream indoor fog and window lighting mitigate this. Live check pending. |
| [hallway_foggy_day_low.png](../game/screenshots/presets/hallway_foggy_day_low.png) | Fog or ambient fill makes the interior or threshold flat relative to the exterior. | Medium | [town.gd line 481](../game/scripts/town.gd#L481), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Upstream indoor fog and window lighting mitigate this. Live check pending. |
| [hallway_night_high.png](../game/screenshots/presets/hallway_night_high.png) | Fixtures read, but much of the stair or bedroom loses detail. | Medium | [world.tscn line 100](../game/world.tscn#L100), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Open for a night walkthrough. Daylight has an upstream fix. |
| [hallway_night_low.png](../game/screenshots/presets/hallway_night_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [porch_dusk_high.png](../game/screenshots/presets/porch_dusk_high.png) | Dusk haze and lamp bloom merge into a strong orange wash on High. | Low | [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for a dusk exposure comparison. Authored preset retained. |
| [porch_dusk_low.png](../game/screenshots/presets/porch_dusk_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [porch_foggy_day_high.png](../game/screenshots/presets/porch_foggy_day_high.png) | None apparent at review scale. | — | — | Reviewed. |
| [porch_foggy_day_low.png](../game/screenshots/presets/porch_foggy_day_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [porch_night_high.png](../game/screenshots/presets/porch_night_high.png) | High sky bounce makes the porch brighter and cooler than Low. | Medium | [lighting_presets.gd line 706](../game/scripts/lighting_presets.gd#L706) | Open for review. 03:00 Foggy keeps the original High sky bounce. |
| [porch_night_low.png](../game/screenshots/presets/porch_night_low.png) | None apparent at review scale. | — | — | Reviewed. |

### game/screenshots/roads_vehicles_day

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [town_car_crashed.png](../game/screenshots/roads_vehicles_day/town_car_crashed.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_car_sedan.png](../game/screenshots/roads_vehicles_day/town_car_sedan.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_car_wagon.png](../game/screenshots/roads_vehicles_day/town_car_wagon.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_crashed_close.png](../game/screenshots/roads_vehicles_day/town_crashed_close.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_east_end.png](../game/screenshots/roads_vehicles_day/town_east_end.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_pickup_bed.png](../game/screenshots/roads_vehicles_day/town_pickup_bed.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_roots_ashgrove.png](../game/screenshots/roads_vehicles_day/town_roots_ashgrove.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_s00_n_-26.png](../game/screenshots/roads_vehicles_day/town_s00_n_-26.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s00_s_-26.png](../game/screenshots/roads_vehicles_day/town_s00_s_-26.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s01_n_-16.png](../game/screenshots/roads_vehicles_day/town_s01_n_-16.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s01_s_-16.png](../game/screenshots/roads_vehicles_day/town_s01_s_-16.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_s02_n_-6.png](../game/screenshots/roads_vehicles_day/town_s02_n_-6.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s02_s_-6.png](../game/screenshots/roads_vehicles_day/town_s02_s_-6.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s03_n_4.png](../game/screenshots/roads_vehicles_day/town_s03_n_4.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_s03_s_4.png](../game/screenshots/roads_vehicles_day/town_s03_s_4.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s04_n_14.png](../game/screenshots/roads_vehicles_day/town_s04_n_14.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s04_s_14.png](../game/screenshots/roads_vehicles_day/town_s04_s_14.png) | Closely spaced hospital window slats form a striped pattern. | Low | [hospital.py line 260](../projects/03-town/tk/hospital.py#L260) | Open for aliasing checks in motion. Z-fighting unconfirmed. |
| [town_s05_n_24.png](../game/screenshots/roads_vehicles_day/town_s05_n_24.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s05_s_24.png](../game/screenshots/roads_vehicles_day/town_s05_s_24.png) | Closely spaced hospital window slats form a striped pattern. | Low | [hospital.py line 260](../projects/03-town/tk/hospital.py#L260) | Open for aliasing checks in motion. Z-fighting unconfirmed. |
| [town_s06_n_33.png](../game/screenshots/roads_vehicles_day/town_s06_n_33.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s06_s_33.png](../game/screenshots/roads_vehicles_day/town_s06_s_33.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s07_e_24.png](../game/screenshots/roads_vehicles_day/town_s07_e_24.png) | Closely spaced hospital window slats form a striped pattern. | Low | [hospital.py line 260](../projects/03-town/tk/hospital.py#L260) | Open for aliasing checks in motion. Z-fighting unconfirmed. |
| [town_s07_w_24.png](../game/screenshots/roads_vehicles_day/town_s07_w_24.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s08_e_32.png](../game/screenshots/roads_vehicles_day/town_s08_e_32.png) | Closely spaced hospital window slats form a striped pattern. | Low | [hospital.py line 260](../projects/03-town/tk/hospital.py#L260) | Open for aliasing checks in motion. Z-fighting unconfirmed. |
| [town_s08_w_32.png](../game/screenshots/roads_vehicles_day/town_s08_w_32.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s09_e_40.png](../game/screenshots/roads_vehicles_day/town_s09_e_40.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s09_w_40.png](../game/screenshots/roads_vehicles_day/town_s09_w_40.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s10_e_48.png](../game/screenshots/roads_vehicles_day/town_s10_e_48.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s10_w_48.png](../game/screenshots/roads_vehicles_day/town_s10_w_48.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s11_e_54.png](../game/screenshots/roads_vehicles_day/town_s11_e_54.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s11_w_54.png](../game/screenshots/roads_vehicles_day/town_s11_w_54.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s90_ash_west.png](../game/screenshots/roads_vehicles_day/town_s90_ash_west.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s91_ash_east.png](../game/screenshots/roads_vehicles_day/town_s91_ash_east.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s92_mill_south.png](../game/screenshots/roads_vehicles_day/town_s92_mill_south.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s93_mill_north.png](../game/screenshots/roads_vehicles_day/town_s93_mill_north.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_sedan_close.png](../game/screenshots/roads_vehicles_day/town_sedan_close.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_stop_approach.png](../game/screenshots/roads_vehicles_day/town_stop_approach.png) | The stop marking breaks up near the pothole. | Low | [street_kit.py line 536](../projects/03-town/tk/street_kit.py#L536) | Open for checking decal layering in motion. Worn paint is intentional. |
| [town_wagon_door.png](../game/screenshots/roads_vehicles_day/town_wagon_door.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_west_car_close.png](../game/screenshots/roads_vehicles_day/town_west_car_close.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_west_end.png](../game/screenshots/roads_vehicles_day/town_west_end.png) | None apparent at review scale. | — | — | Reviewed. |

### game/screenshots

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [stairs_high.png](../game/screenshots/stairs_high.png) | Fixtures read, but much of the stair or bedroom loses detail. | Medium | [world.tscn line 100](../game/world.tscn#L100), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Open for a night walkthrough. Daylight has an upstream fix. |
| [stairs_low.png](../game/screenshots/stairs_low.png) | None apparent at review scale. | — | — | Reviewed. |

### game/screenshots/time_weather

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [front_door_0300_clear_low.png](../game/screenshots/time_weather/front_door_0300_clear_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [front_door_0300_foggy_low.png](../game/screenshots/time_weather/front_door_0300_foggy_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [front_door_0600_clear_low.png](../game/screenshots/time_weather/front_door_0600_clear_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [front_door_0600_foggy_low.png](../game/screenshots/time_weather/front_door_0600_foggy_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [front_door_1000_clear_low.png](../game/screenshots/time_weather/front_door_1000_clear_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [front_door_1000_foggy_low.png](../game/screenshots/time_weather/front_door_1000_foggy_low.png) | Fog or ambient fill makes the interior or threshold flat relative to the exterior. | Medium | [town.gd line 481](../game/scripts/town.gd#L481), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Upstream indoor fog and window lighting mitigate this. Live check pending. |
| [front_door_1700_clear_low.png](../game/screenshots/time_weather/front_door_1700_clear_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [front_door_1700_foggy_low.png](../game/screenshots/time_weather/front_door_1700_foggy_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_0300_clear_low.png](../game/screenshots/time_weather/junction_0300_clear_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_0300_foggy_low.png](../game/screenshots/time_weather/junction_0300_foggy_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_0600_clear_low.png](../game/screenshots/time_weather/junction_0600_clear_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_0600_foggy_low.png](../game/screenshots/time_weather/junction_0600_foggy_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_1000_clear_low.png](../game/screenshots/time_weather/junction_1000_clear_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_1000_foggy_low.png](../game/screenshots/time_weather/junction_1000_foggy_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_1700_clear_low.png](../game/screenshots/time_weather/junction_1700_clear_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_1700_foggy_low.png](../game/screenshots/time_weather/junction_1700_foggy_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [living_room_0300_clear_low.png](../game/screenshots/time_weather/living_room_0300_clear_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [living_room_0300_foggy_low.png](../game/screenshots/time_weather/living_room_0300_foggy_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [living_room_0600_clear_low.png](../game/screenshots/time_weather/living_room_0600_clear_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [living_room_0600_foggy_low.png](../game/screenshots/time_weather/living_room_0600_foggy_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [living_room_1000_clear_low.png](../game/screenshots/time_weather/living_room_1000_clear_low.png) | Fog or ambient fill makes the interior or threshold flat relative to the exterior. | Medium | [town.gd line 481](../game/scripts/town.gd#L481), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Upstream indoor fog and window lighting mitigate this. Live check pending. |
| [living_room_1000_foggy_low.png](../game/screenshots/time_weather/living_room_1000_foggy_low.png) | Fog or ambient fill makes the interior or threshold flat relative to the exterior. | Medium | [town.gd line 481](../game/scripts/town.gd#L481), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Upstream indoor fog and window lighting mitigate this. Live check pending. |
| [living_room_1700_clear_low.png](../game/screenshots/time_weather/living_room_1700_clear_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [living_room_1700_foggy_low.png](../game/screenshots/time_weather/living_room_1700_foggy_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [sheet_all.jpg](../game/screenshots/time_weather/sheet_all.jpg) | Archived comparison sheet. Preset differences are recorded where visible in its source frames. | — | Comparison reference | Reviewed. |

### game/screenshots/town

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [contact_sheet_high.jpg](../game/screenshots/town/contact_sheet_high.jpg) | Archived comparison sheet. Preset differences are recorded where visible in its source frames. | — | Comparison reference | Reviewed. |
| [contact_sheet_low.jpg](../game/screenshots/town/contact_sheet_low.jpg) | Archived comparison sheet. Preset differences are recorded where visible in its source frames. | — | Comparison reference | Reviewed. |
| [detail_pass_low.jpg](../game/screenshots/town/detail_pass_low.jpg) | Archived comparison sheet. Preset differences are recorded where visible in its source frames. | — | Comparison reference | Reviewed. |
| [front_door_clear_day_high.png](../game/screenshots/town/front_door_clear_day_high.png) | None apparent at review scale. | — | — | Reviewed. |
| [front_door_clear_day_low.png](../game/screenshots/town/front_door_clear_day_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [front_door_dusk_high.png](../game/screenshots/town/front_door_dusk_high.png) | Dusk haze and lamp bloom merge into a strong orange wash on High. | Low | [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for a dusk exposure comparison. Authored preset retained. |
| [front_door_dusk_low.png](../game/screenshots/town/front_door_dusk_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [front_door_foggy_day_high.png](../game/screenshots/town/front_door_foggy_day_high.png) | Fog or ambient fill makes the interior or threshold flat relative to the exterior. | Medium | [town.gd line 481](../game/scripts/town.gd#L481), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Upstream indoor fog and window lighting mitigate this. Live check pending. |
| [front_door_foggy_day_low.png](../game/screenshots/town/front_door_foggy_day_low.png) | Fog or ambient fill makes the interior or threshold flat relative to the exterior. | Medium | [town.gd line 481](../game/scripts/town.gd#L481), [house_daylight.gd line 129](../game/scripts/world/house_daylight.gd#L129) | Upstream indoor fog and window lighting mitigate this. Live check pending. |
| [front_door_night_high.png](../game/screenshots/town/front_door_night_high.png) | None apparent at review scale. | — | — | Reviewed. |
| [front_door_night_low.png](../game/screenshots/town/front_door_night_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_clear_day_high.png](../game/screenshots/town/junction_clear_day_high.png) | Isolated wet-road glints dominate the local road value. | Low | [town.gd line 364](../game/scripts/town.gd#L364) | Open for checking exposure and reflections in motion. Existing roughness treatment retained. |
| [junction_clear_day_low.png](../game/screenshots/town/junction_clear_day_low.png) | Isolated wet-road glints dominate the local road value. | Low | [town.gd line 364](../game/scripts/town.gd#L364) | Open for checking exposure and reflections in motion. Existing roughness treatment retained. |
| [junction_dusk_high.png](../game/screenshots/town/junction_dusk_high.png) | Dusk haze and lamp bloom merge into a strong orange wash on High. | Low | [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for a dusk exposure comparison. Authored preset retained. |
| [junction_dusk_low.png](../game/screenshots/town/junction_dusk_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_foggy_day_high.png](../game/screenshots/town/junction_foggy_day_high.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_foggy_day_low.png](../game/screenshots/town/junction_foggy_day_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_night_high.png](../game/screenshots/town/junction_night_high.png) | None apparent at review scale. | — | — | Reviewed. |
| [junction_night_low.png](../game/screenshots/town/junction_night_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [side_street_clear_day_high.png](../game/screenshots/town/side_street_clear_day_high.png) | Isolated wet-road glints dominate the local road value. | Low | [town.gd line 364](../game/scripts/town.gd#L364) | Open for checking exposure and reflections in motion. Existing roughness treatment retained. |
| [side_street_clear_day_low.png](../game/screenshots/town/side_street_clear_day_low.png) | Isolated wet-road glints dominate the local road value. | Low | [town.gd line 364](../game/scripts/town.gd#L364) | Open for checking exposure and reflections in motion. Existing roughness treatment retained. |
| [side_street_dusk_high.png](../game/screenshots/town/side_street_dusk_high.png) | Dusk haze and lamp bloom merge into a strong orange wash on High. | Low | [lighting_presets.gd line 660](../game/scripts/lighting_presets.gd#L660) | Open for a dusk exposure comparison. Authored preset retained. |
| [side_street_dusk_low.png](../game/screenshots/town/side_street_dusk_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [side_street_foggy_day_high.png](../game/screenshots/town/side_street_foggy_day_high.png) | None apparent at review scale. | — | — | Reviewed. |
| [side_street_foggy_day_low.png](../game/screenshots/town/side_street_foggy_day_low.png) | None apparent at review scale. | — | — | Reviewed. |
| [side_street_night_high.png](../game/screenshots/town/side_street_night_high.png) | Isolated wet-road glints dominate the local road value. | Low | [town.gd line 364](../game/scripts/town.gd#L364) | Open for checking exposure and reflections in motion. Existing roughness treatment retained. |
| [side_street_night_low.png](../game/screenshots/town/side_street_night_low.png) | None apparent at review scale. | — | — | Reviewed. |

### game/screenshots

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [town_back_fence.png](../game/screenshots/town_back_fence.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_car_crashed.png](../game/screenshots/town_car_crashed.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_car_sedan.png](../game/screenshots/town_car_sedan.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_car_wagon.png](../game/screenshots/town_car_wagon.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_car_west.png](../game/screenshots/town_car_west.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_crashed_close.png](../game/screenshots/town_crashed_close.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_crashed_glass.png](../game/screenshots/town_crashed_glass.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_east_end.png](../game/screenshots/town_east_end.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_fallen_fence.png](../game/screenshots/town_fallen_fence.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_fallen_stump.png](../game/screenshots/town_fallen_stump.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_fallen_tree.png](../game/screenshots/town_fallen_tree.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_house_l3_ac.png](../game/screenshots/town_house_l3_ac.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_house_l3_meter.png](../game/screenshots/town_house_l3_meter.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_house_l4.png](../game/screenshots/town_house_l4.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_house_l5.png](../game/screenshots/town_house_l5.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_l4_fence.png](../game/screenshots/town_l4_fence.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_l4_fence_w.png](../game/screenshots/town_l4_fence_w.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_l5_fence.png](../game/screenshots/town_l5_fence.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_l5_fence_e.png](../game/screenshots/town_l5_fence_e.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_leaves_fall.png](../game/screenshots/town_leaves_fall.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l10_back.png](../game/screenshots/town_lot_l10_back.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_lot_l10_front.png](../game/screenshots/town_lot_l10_front.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l1_back.png](../game/screenshots/town_lot_l1_back.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_lot_l1_front.png](../game/screenshots/town_lot_l1_front.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l2_back.png](../game/screenshots/town_lot_l2_back.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_lot_l2_front.png](../game/screenshots/town_lot_l2_front.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l3_back.png](../game/screenshots/town_lot_l3_back.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_lot_l3_front.png](../game/screenshots/town_lot_l3_front.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l4_back.png](../game/screenshots/town_lot_l4_back.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_lot_l4_front.png](../game/screenshots/town_lot_l4_front.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l5_back.png](../game/screenshots/town_lot_l5_back.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l5_front.png](../game/screenshots/town_lot_l5_front.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l6_back.png](../game/screenshots/town_lot_l6_back.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l6_front.png](../game/screenshots/town_lot_l6_front.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l8_back.png](../game/screenshots/town_lot_l8_back.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_lot_l8_front.png](../game/screenshots/town_lot_l8_front.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l9_back.png](../game/screenshots/town_lot_l9_back.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_lot_l9_front.png](../game/screenshots/town_lot_l9_front.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_map_north.png](../game/screenshots/town_map_north.png) | The gameplay look obscures the navigation layout from the map camera. | Low | [town_views.gd line 20](../game/tools/town_views.gd#L20) | Open for replacing these diagnostic captures. |
| [town_map_top.png](../game/screenshots/town_map_top.png) | The gameplay look obscures the navigation layout from the map camera. | Low | [town_views.gd line 20](../game/tools/town_views.gd#L20) | Open for replacing these diagnostic captures. |
| [town_mill_breach.png](../game/screenshots/town_mill_breach.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_checkpoint.png](../game/screenshots/town_mill_checkpoint.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_facade.png](../game/screenshots/town_mill_facade.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_gate.png](../game/screenshots/town_mill_gate.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_road_back.png](../game/screenshots/town_mill_road_back.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_road_mid.png](../game/screenshots/town_mill_road_mid.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_sign.png](../game/screenshots/town_mill_sign.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_mill_yard.png](../game/screenshots/town_mill_yard.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_pickup_bed.png](../game/screenshots/town_pickup_bed.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_roots_ashgrove.png](../game/screenshots/town_roots_ashgrove.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s00_n_-26.png](../game/screenshots/town_s00_n_-26.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_s00_s_-26.png](../game/screenshots/town_s00_s_-26.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s01_n_-16.png](../game/screenshots/town_s01_n_-16.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_s01_s_-16.png](../game/screenshots/town_s01_s_-16.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_s02_n_-6.png](../game/screenshots/town_s02_n_-6.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_s02_s_-6.png](../game/screenshots/town_s02_s_-6.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_s03_n_4.png](../game/screenshots/town_s03_n_4.png) | Broad dry lawn areas repeat a similar texture. | Low | [town.gd line 640](../game/scripts/town.gd#L640) | Open for terrain and material review. |
| [town_s03_s_4.png](../game/screenshots/town_s03_s_4.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s04_n_14.png](../game/screenshots/town_s04_n_14.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s04_s_14.png](../game/screenshots/town_s04_s_14.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s05_n_24.png](../game/screenshots/town_s05_n_24.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s05_s_24.png](../game/screenshots/town_s05_s_24.png) | Closely spaced hospital window slats form a striped pattern. | Low | [hospital.py line 260](../projects/03-town/tk/hospital.py#L260) | Open for aliasing checks in motion. Z-fighting unconfirmed. |
| [town_s06_n_33.png](../game/screenshots/town_s06_n_33.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s06_s_33.png](../game/screenshots/town_s06_s_33.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s07_e_24.png](../game/screenshots/town_s07_e_24.png) | Closely spaced hospital window slats form a striped pattern. | Low | [hospital.py line 260](../projects/03-town/tk/hospital.py#L260) | Open for aliasing checks in motion. Z-fighting unconfirmed. |
| [town_s07_w_24.png](../game/screenshots/town_s07_w_24.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s08_e_32.png](../game/screenshots/town_s08_e_32.png) | Closely spaced hospital window slats form a striped pattern. | Low | [hospital.py line 260](../projects/03-town/tk/hospital.py#L260) | Open for aliasing checks in motion. Z-fighting unconfirmed. |
| [town_s08_w_32.png](../game/screenshots/town_s08_w_32.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s09_e_40.png](../game/screenshots/town_s09_e_40.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s09_w_40.png](../game/screenshots/town_s09_w_40.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s10_e_48.png](../game/screenshots/town_s10_e_48.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s10_w_48.png](../game/screenshots/town_s10_w_48.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s11_e_54.png](../game/screenshots/town_s11_e_54.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s11_w_54.png](../game/screenshots/town_s11_w_54.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s90_ash_west.png](../game/screenshots/town_s90_ash_west.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s91_ash_east.png](../game/screenshots/town_s91_ash_east.png) | Isolated wet-road glints dominate the local road value. | Low | [town.gd line 364](../game/scripts/town.gd#L364) | Open for checking exposure and reflections in motion. Existing roughness treatment retained. |
| [town_s92_mill_south.png](../game/screenshots/town_s92_mill_south.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_s93_mill_north.png](../game/screenshots/town_s93_mill_north.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_sedan_close.png](../game/screenshots/town_sedan_close.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_sedan_rear.png](../game/screenshots/town_sedan_rear.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_stop_approach.png](../game/screenshots/town_stop_approach.png) | The stop marking breaks up near the pothole. | Low | [street_kit.py line 536](../projects/03-town/tk/street_kit.py#L536) | Open for checking decal layering in motion. Worn paint is intentional. |
| [town_tree_base.png](../game/screenshots/town_tree_base.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_tree_close.png](../game/screenshots/town_tree_close.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_tree_edge.png](../game/screenshots/town_tree_edge.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_tree_street.png](../game/screenshots/town_tree_street.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_wagon_close.png](../game/screenshots/town_wagon_close.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_wagon_door.png](../game/screenshots/town_wagon_door.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_west_car_close.png](../game/screenshots/town_west_car_close.png) | None apparent at review scale. | — | — | Reviewed. |
| [town_west_end.png](../game/screenshots/town_west_end.png) | None apparent at review scale. | — | — | Reviewed. |

### projects/01-house-interior/renders

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [01_layout_plan.png](../projects/01-house-interior/renders/01_layout_plan.png) | Layout diagram. Lighting and gameplay behavior cannot be assessed from it. | — | Design reference | Reviewed. |
| [02_blockout_axon_0.png](../projects/01-house-interior/renders/02_blockout_axon_0.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [02_blockout_axon_1.png](../projects/01-house-interior/renders/02_blockout_axon_1.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [02_blockout_hall.png](../projects/01-house-interior/renders/02_blockout_hall.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [02_blockout_landing.png](../projects/01-house-interior/renders/02_blockout_landing.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [03_structure_axon_0.png](../projects/01-house-interior/renders/03_structure_axon_0.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [03_structure_axon_1.png](../projects/01-house-interior/renders/03_structure_axon_1.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [03_structure_bedroom.png](../projects/01-house-interior/renders/03_structure_bedroom.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [03_structure_hall.png](../projects/01-house-interior/renders/03_structure_hall.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [03_structure_landing.png](../projects/01-house-interior/renders/03_structure_landing.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [03_structure_living.png](../projects/01-house-interior/renders/03_structure_living.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [03_structure_stairs.png](../projects/01-house-interior/renders/03_structure_stairs.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [04_materials_axon_0.png](../projects/01-house-interior/renders/04_materials_axon_0.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [04_materials_axon_1.png](../projects/01-house-interior/renders/04_materials_axon_1.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [04_materials_bedroom.png](../projects/01-house-interior/renders/04_materials_bedroom.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [04_materials_boxroom.png](../projects/01-house-interior/renders/04_materials_boxroom.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [04_materials_hall.png](../projects/01-house-interior/renders/04_materials_hall.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [04_materials_landing.png](../projects/01-house-interior/renders/04_materials_landing.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [04_materials_living.png](../projects/01-house-interior/renders/04_materials_living.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [05_props_axon_0.png](../projects/01-house-interior/renders/05_props_axon_0.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [05_props_axon_1.png](../projects/01-house-interior/renders/05_props_axon_1.png) | House construction stage. Incomplete furnishing or neutral work lighting is expected. | — | Source art build reference | Reviewed. |
| [05_props_bedroom.png](../projects/01-house-interior/renders/05_props_bedroom.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [05_props_boxroom.png](../projects/01-house-interior/renders/05_props_boxroom.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [05_props_hall.png](../projects/01-house-interior/renders/05_props_hall.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [05_props_landing.png](../projects/01-house-interior/renders/05_props_landing.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [05_props_living.png](../projects/01-house-interior/renders/05_props_living.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [05_props_stairs.png](../projects/01-house-interior/renders/05_props_stairs.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [06_lighting_hero_bedroom.png](../projects/01-house-interior/renders/06_lighting_hero_bedroom.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [06_lighting_hero_hallway.png](../projects/01-house-interior/renders/06_lighting_hero_hallway.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [06_lighting_hero_stairs.png](../projects/01-house-interior/renders/06_lighting_hero_stairs.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [07_exterior_hero_porch.png](../projects/01-house-interior/renders/07_exterior_hero_porch.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [08_layout_plan_kitchen_bathroom.png](../projects/01-house-interior/renders/08_layout_plan_kitchen_bathroom.png) | Layout diagram. Lighting and gameplay behavior cannot be assessed from it. | — | Design reference | Reviewed. |
| [08_rooms_axon_0.png](../projects/01-house-interior/renders/08_rooms_axon_0.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [08_rooms_axon_1.png](../projects/01-house-interior/renders/08_rooms_axon_1.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [09_props_bathroom.png](../projects/01-house-interior/renders/09_props_bathroom.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [09_props_bathroom_bath.png](../projects/01-house-interior/renders/09_props_bathroom_bath.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [09_props_bathroom_sink.png](../projects/01-house-interior/renders/09_props_bathroom_sink.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [09_props_kitchen.png](../projects/01-house-interior/renders/09_props_kitchen.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [09_props_kitchen_fridge.png](../projects/01-house-interior/renders/09_props_kitchen_fridge.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [09_props_kitchen_sink.png](../projects/01-house-interior/renders/09_props_kitchen_sink.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [10_detail_hero_bathroom.png](../projects/01-house-interior/renders/10_detail_hero_bathroom.png) | The Blender hero view loses deep room detail. | Medium | [lighting.py line 197](../projects/01-house-interior/hb/lighting.py#L197) | Open in source art. The Godot room fills are separate. |
| [10_detail_hero_hallway.png](../projects/01-house-interior/renders/10_detail_hero_hallway.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [10_detail_hero_kitchen.png](../projects/01-house-interior/renders/10_detail_hero_kitchen.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [10_detail_hero_living.png](../projects/01-house-interior/renders/10_detail_hero_living.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [11_layout_plan_utility.png](../projects/01-house-interior/renders/11_layout_plan_utility.png) | Layout diagram. Lighting and gameplay behavior cannot be assessed from it. | — | Design reference | Reviewed. |
| [12_rooms_hero_bathroom.png](../projects/01-house-interior/renders/12_rooms_hero_bathroom.png) | The Blender hero view loses deep room detail. | Medium | [lighting.py line 197](../projects/01-house-interior/hb/lighting.py#L197) | Open in source art. The Godot room fills are separate. |
| [12_rooms_hero_bedroom.png](../projects/01-house-interior/renders/12_rooms_hero_bedroom.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [12_rooms_hero_hallway.png](../projects/01-house-interior/renders/12_rooms_hero_hallway.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [12_rooms_hero_kitchen.png](../projects/01-house-interior/renders/12_rooms_hero_kitchen.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [12_rooms_hero_landing.png](../projects/01-house-interior/renders/12_rooms_hero_landing.png) | The Blender hero view loses deep room detail. Luma below 16 in 85% of pixels. | Medium | [lighting.py line 197](../projects/01-house-interior/hb/lighting.py#L197) | Open in source art. The Godot room fills are separate. |
| [12_rooms_hero_living.png](../projects/01-house-interior/renders/12_rooms_hero_living.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [12_rooms_hero_utility.png](../projects/01-house-interior/renders/12_rooms_hero_utility.png) | The Blender hero view loses deep room detail. Luma below 16 in 100% of pixels. | Medium | [lighting.py line 197](../projects/01-house-interior/hb/lighting.py#L197) | Open in source art. The Godot room fills are separate. |
| [12_rooms_work_hero_bathroom.png](../projects/01-house-interior/renders/12_rooms_work_hero_bathroom.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [12_rooms_work_hero_landing.png](../projects/01-house-interior/renders/12_rooms_work_hero_landing.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [12_rooms_work_hero_utility.png](../projects/01-house-interior/renders/12_rooms_work_hero_utility.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_bathroom.png](../projects/01-house-interior/renders/13_before_bathroom.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_bathroom_sink.png](../projects/01-house-interior/renders/13_before_bathroom_sink.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_bedroom.png](../projects/01-house-interior/renders/13_before_bedroom.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_bedroom_back.png](../projects/01-house-interior/renders/13_before_bedroom_back.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_ext_back.png](../projects/01-house-interior/renders/13_before_ext_back.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_ext_back_corner.png](../projects/01-house-interior/renders/13_before_ext_back_corner.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_ext_back_door.png](../projects/01-house-interior/renders/13_before_ext_back_door.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_ext_east.png](../projects/01-house-interior/renders/13_before_ext_east.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_ext_front.png](../projects/01-house-interior/renders/13_before_ext_front.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_ext_porch.png](../projects/01-house-interior/renders/13_before_ext_porch.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_ext_west.png](../projects/01-house-interior/renders/13_before_ext_west.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_hall.png](../projects/01-house-interior/renders/13_before_hall.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_hall_back.png](../projects/01-house-interior/renders/13_before_hall_back.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_kitchen.png](../projects/01-house-interior/renders/13_before_kitchen.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_kitchen_fridge.png](../projects/01-house-interior/renders/13_before_kitchen_fridge.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_kitchen_sink.png](../projects/01-house-interior/renders/13_before_kitchen_sink.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_landing.png](../projects/01-house-interior/renders/13_before_landing.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_living.png](../projects/01-house-interior/renders/13_before_living.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_living_back.png](../projects/01-house-interior/renders/13_before_living_back.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_stairs.png](../projects/01-house-interior/renders/13_before_stairs.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [13_before_utility.png](../projects/01-house-interior/renders/13_before_utility.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_bathroom.png](../projects/01-house-interior/renders/14_after_bathroom.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_bathroom_sink.png](../projects/01-house-interior/renders/14_after_bathroom_sink.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_bedroom.png](../projects/01-house-interior/renders/14_after_bedroom.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_bedroom_back.png](../projects/01-house-interior/renders/14_after_bedroom_back.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_ext_back.png](../projects/01-house-interior/renders/14_after_ext_back.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_ext_back_corner.png](../projects/01-house-interior/renders/14_after_ext_back_corner.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_ext_back_door.png](../projects/01-house-interior/renders/14_after_ext_back_door.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_ext_chimney.png](../projects/01-house-interior/renders/14_after_ext_chimney.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_ext_east.png](../projects/01-house-interior/renders/14_after_ext_east.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_ext_front.png](../projects/01-house-interior/renders/14_after_ext_front.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_ext_porch.png](../projects/01-house-interior/renders/14_after_ext_porch.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_ext_west.png](../projects/01-house-interior/renders/14_after_ext_west.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_ext_yard.png](../projects/01-house-interior/renders/14_after_ext_yard.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_hall.png](../projects/01-house-interior/renders/14_after_hall.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_hall_back.png](../projects/01-house-interior/renders/14_after_hall_back.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_kitchen.png](../projects/01-house-interior/renders/14_after_kitchen.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_kitchen_fridge.png](../projects/01-house-interior/renders/14_after_kitchen_fridge.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_kitchen_sink.png](../projects/01-house-interior/renders/14_after_kitchen_sink.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_landing.png](../projects/01-house-interior/renders/14_after_landing.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_living.png](../projects/01-house-interior/renders/14_after_living.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_living_back.png](../projects/01-house-interior/renders/14_after_living_back.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_stairs.png](../projects/01-house-interior/renders/14_after_stairs.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |
| [14_after_utility.png](../projects/01-house-interior/renders/14_after_utility.png) | None apparent at review scale. Offline house reference. | — | Source art reference | Reviewed. |

### projects/03-town/renders

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [01_town_plan.png](../projects/03-town/renders/01_town_plan.png) | Layout diagram. Lighting and gameplay behavior cannot be assessed from it. | — | Design reference | Reviewed. |
| [02_kit_cars.png](../projects/03-town/renders/02_kit_cars.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [02_kit_house_sample.png](../projects/03-town/renders/02_kit_house_sample.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [02_kit_houses.png](../projects/03-town/renders/02_kit_houses.png) | Kit parts are deliberately laid out apart from assembled buildings. | — | [TOWN.md line 44](../docs/TOWN.md#L44) | Reference layout. |
| [02_kit_street.png](../projects/03-town/renders/02_kit_street.png) | Kit parts are deliberately laid out apart from assembled buildings. | — | [TOWN.md line 44](../docs/TOWN.md#L44) | Reference layout. |
| [03_detail_curb.png](../projects/03-town/renders/03_detail_curb.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [03_detail_pothole.png](../projects/03-town/renders/03_detail_pothole.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [03_front_door.png](../projects/03-town/renders/03_front_door.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [03_house_lot.png](../projects/03-town/renders/03_house_lot.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [03_junction.png](../projects/03-town/renders/03_junction.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [03_mill_road_end.png](../projects/03-town/renders/03_mill_road_end.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [03_porch_16.png](../projects/03-town/renders/03_porch_16.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [03_side_street.png](../projects/03-town/renders/03_side_street.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [04_car_curb_day.png](../projects/03-town/renders/04_car_curb_day.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [04_front_door_day.png](../projects/03-town/renders/04_front_door_day.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [04_house_lot_day.png](../projects/03-town/renders/04_house_lot_day.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [04_junction_day.png](../projects/03-town/renders/04_junction_day.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [04_mill_day.png](../projects/03-town/renders/04_mill_day.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [04_mill_road_end_day.png](../projects/03-town/renders/04_mill_road_end_day.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [04_porch_16_day.png](../projects/03-town/renders/04_porch_16_day.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [04_side_street_day.png](../projects/03-town/renders/04_side_street_day.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |

### projects/03-character/renders

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [human_back.png](../projects/03-character/renders/human_back.png) | Neutral T-pose asset turntable. | — | Source asset reference | No gameplay issue assigned. |
| [human_front.png](../projects/03-character/renders/human_front.png) | Neutral T-pose asset turntable. | — | Source asset reference | No gameplay issue assigned. |
| [human_side.png](../projects/03-character/renders/human_side.png) | Neutral T-pose asset turntable. | — | Source asset reference | No gameplay issue assigned. |
| [rifle_detail.png](../projects/03-character/renders/rifle_detail.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [rifle_parts.png](../projects/03-character/renders/rifle_parts.png) | Detached magazine is part of the exploded asset view. | — | Source asset reference | No gameplay issue assigned. |
| [rifle_side.png](../projects/03-character/renders/rifle_side.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |

### projects/02-soldier/renders

| Image | Observation | Severity | Source | Status |
| --- | --- | --- | --- | --- |
| [rifle.png](../projects/02-soldier/renders/rifle.png) | None apparent at review scale. Offline render. | — | Source art reference | Reviewed. |
| [soldier_back.png](../projects/02-soldier/renders/soldier_back.png) | Neutral T-pose asset turntable. | — | Source asset reference | No gameplay issue assigned. |
| [soldier_front.png](../projects/02-soldier/renders/soldier_front.png) | Neutral T-pose asset turntable. | — | Source asset reference | No gameplay issue assigned. |
| [soldier_side.png](../projects/02-soldier/renders/soldier_side.png) | Neutral T-pose asset turntable. | — | Source asset reference | No gameplay issue assigned. |

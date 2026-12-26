# 03 Character · Millworker, base human and carbine

## Playable millworker

The [civilian](../../docs/ART_BIBLE.md) wears a canvas work coat over a
flannel shirt, denim, a ribbed watch cap, leather gloves and boots. The
shoulder strap follows the coat when the rifle is on the player's back.
The original rig and all the existing animation clips are still in use.

The neutral portrait uses the original skin, stubble and iris maps.
[CharacterLook](../../game/scripts/character_look.gd) and the Blender
preview halve the pore normal strength and use a broader reflection on
the skin than on the eye. Skin at IOR 1.40 reflects about 2.8% of direct
light at normal incidence. Forward+ also uses skin scattering.

From the repository root, with the Git LFS files present, Python with
NumPy and Pillow, Blender 5.2.3 and Godot 4.7.2 installed, run

```bash
godot --headless --path game --script ../scripts/bake-finishes.gd -- duck selvedge fisherman buffalo buckskin enamel
blender -b --factory-startup --python-exit-code 1 -P projects/03-character/build.py
godot --headless --path game --import
scripts/game-selftests.sh worker
```

The build is offline. It reads `game/assets/character/character.fbx`, the
project's existing rigged source. Keep that file. The armature's 65 local
rests must agree with the original, including the basis at the hips.

The six clip FBXs include a copy of the old body. The checked-in Godot
import settings skip `Skeleton3D/human` in just those scenes. Expect a
skeleton and animation player when opening a clip in the editor. Use
`millworker.glb` for the dressed character or `character.fbx` for the
original mesh. If you replace a clip, check the mesh path under Advanced
Import Settings and run the worker test even with a warm clip cache.
Godot still extracts the FBX textures beside the sources. The **Chernobyl
Town** export excludes the six copies per motion clip and ships the
shared `character_*.png` set. A worker test inside that build checks both.

| Source | Role |
| --- | --- |
| `civilian.py` | Recut the jeans, reshape the face, shorten the hair and build the cap and gloves around the existing finger chains. |
| `outerwear.py`, `webbing.py` | Cut the coat and sleeves, fold the collar and fit the sling to the attachment on the spine. |
| `worker_mesh.py` | Project weights onto the garment, keep up to four influences, author UVs and bake contact shade and wear into vertex colours. |
| [Surface images](../../game/assets/finishes/) | The jacket, denim, flannel, wool and gloves use original photographic textures with separate tangent normals and roughness in green. |
| `workwear_maps.py` | Legacy 512 px studies and the original iris map. Only the iris is still used by the playable worker. |
| `worker_preview.py` | Pack the materials, studio lights and camera into `millworker.blend` for inspection. |

`game/assets/character/millworker.glb` has 53,774 triangles on the body
and 1,314 on the separate strap, before Godot generates lower detail levels.
It contains the mesh and material slots. [CharacterLook](../../game/scripts/character_look.gd)
binds the shared texture files at runtime. The standalone GLB therefore
looks different from the packed Blender scene and the game.

The shared grey images take their colour from the existing garment dye.
Only the shirt carries its coloured check directly in the image. The
trousers have their own material slot so the same weights and UVs can
show a diagonal twill without applying that weave to the coat. The
[material register](../../docs/ASSET_CREDITS.md) lists the source images.
The offline conversion above is optional when the data maps are present.

For consistent photos of the actual Godot poses, run

```bash
godot --path game --resolution 1280x960 --fixed-fps 60 \
  --rendering-method gl_compatibility --rendering-driver opengl3 \
  --script res://tools/worker_portraits.gd -- --out="$PWD/.scratch/worker"
```

`--stock-worker` chooses the FBX mesh while keeping the current pose
modifiers. The [portrait](../../docs/bigger-world/worker.jpg) and
[motion](../../docs/bigger-world/pose.jpg) comparisons use the original
game code at `481b68b` for the left column.

To repeat all 84 studio comparisons against an imported checkout in
`../old-town`, run `scripts/compare-town.sh ../old-town studio`. Both
[character_check.gd](../../game/tools/character_check.gd) and
[holster_check.gd](../../game/tools/holster_check.gd) take
`--step-poses` and `--out=/absolute/path` after the Godot argument
separator `--`. Stepping holds the animation at the same point while
the cameras move. Without that flag the animation continues between
exposures.

## Original base human

![Front](renders/human_front.png)

![Rifle](renders/rifle_side.png)

Made with **MPFB2 2.0.18**, the MakeHuman add-on for Blender, and the
MakeHuman system asset pack. Nothing about the body, face or clothes is
scripted geometry: `human.py` only picks MakeHuman's settings, poses the arms
with MakeHuman's own rig and T-pose, and removes skin that clothes cover.

| | |
| --- | --- |
| Triangles | 29,856 (skin 15,656, outfit 5,996, boots 4,128, hair 3,344, eyes and lashes 732) |
| Height | 1.80 m to the top of the head in boots, 1.82 m with hair |
| Pose | T-pose: arms level to within 0.01°, palms down, fingers slightly apart |
| Mesh | One object, six materials, feet on the ground at the origin, facing -Y |
| Textures | 2K base colour, normal and roughness for skin, outfit and boots; 2K hair; 1K eyes and lashes |

MakeHuman settings: male, age 0.56, muscle 0.52, weight 0.50, average
proportions; skin `middleage_caucasian_male`; hair `short02`; clothes
`male_casualsuit05` and `shoes03`.

`export/human_tpose.fbx` has no skeleton and its textures are embedded: upload
it to [Mixamo](https://www.mixamo.com) as it is and place the markers. The
`.glb` is the same mesh for looking at in Godot or a browser.

## The carbine

The first-pass rifle's design (flat-top upper, slotted handguard, skeleton
stock, angled magazine, compact optic, fore grip), modelled again at the size
of a real 5.56 carbine. It is an original design and copies no real firearm.

| | |
| --- | --- |
| Triangles | 5,972 in all |
| Size | 0.886 m long, 0.356 m tall, 51 mm wide; 0.35 m length of pull |
| Objects | `rifle` and four moving parts parented to it (below); one material |
| Axes | Muzzle along -Y in Blender (+Z in Godot); origin at the top of the pistol grip |
| Textures | 2K base colour, normal, roughness, metallic and emissive (the reticle) |

The moving parts are separate objects so they can be animated. Each has its
origin where it moves from, and carries its travel as custom properties
(glTF extras in Godot):

| Object | Pivot | Motion |
| --- | --- | --- |
| `rifle_magazine` | top of the magazine, in the well | slides down and out, about 0.20 m |
| `rifle_bolt` | middle of the bolt carrier | slides back (+Y) 0.085 m |
| `rifle_charging_handle` | its front edge | slides back (+Y) 0.075 m |
| `rifle_trigger` | its pin | turns about X, 12 degrees |

The pistol grip and fore grip are lofted through oval sections, with a palm
swell and a flared base. The optic has a lit reticle (a dot and four ticks)
on the shooter's side of its rear lens.

![Parts](renders/rifle_parts.png)

Edges are chamfered in the mesh and rounded in the normal map. The wear is
baked, not painted: Cycles records where the convex edges, the recesses and
each material are, and `compose()` in `rifle.py` turns that into anodised
aluminium worn to bare metal on its edges, phosphated steel with rust blooms,
moulded polymer polished where it is handled, and dust in the recesses.

## Base human and carbine sources

| File | What it is |
| --- | --- |
| `fetch.py` | Downloads MPFB2 and the asset pack (checksummed) into `assets/cache/mpfb/` and installs the add-on |
| `textures.py` | Makes the human's texture sets from the MakeHuman maps |
| `human.py` | Builds, exports and renders the human |
| `rifle.py` | Builds, bakes, exports and renders the carbine |
| `export/` | `human_tpose.fbx`, `rifle.fbx`, and a `.glb` of each |
| `mixamo/` | Where the rigged character and its animations go: see `mixamo/README.md` |
| `textures/` | The texture sets, as files |
| `renders/` | `human_{front,side,back}.png`, `rifle_{side,detail,parts}.png` |

```bash
python3 projects/03-character/fetch.py
python3 projects/03-character/textures.py
blender -b --python projects/03-character/human.py
blender -b --python projects/03-character/rifle.py
```

## Licences

- MPFB2 is GPL-3.0-or-later. It is a tool here: its code is not in this
  repository.
- The MakeHuman assets used (base mesh, targets, skin, hair, clothes) are CC0.
  Characters exported from MakeHuman are CC0 as well.

## Limitations of the original source models

- The face is MakeHuman's average face. It is realistic in proportion but
  generic, and its skin has only a colour photo behind it: the normal and
  roughness maps are derived from that photo, so there are no sculpted pores
  or wrinkles.
- Hair is a low-polygon cap with a painted texture, not hair cards.
- The jacket and jeans are MakeHuman's stock outfit at 6,000 triangles. The
  folds are in the normal map only, and the jacket is cut loose.
- 29,856 triangles is at the top of the 20-30k budget. Over half is the head
  and hands, which MakeHuman models densely (inner mouth included).
- The teeth and tongue were left out to stay in budget, so the mouth cannot
  open onto anything yet.
- The rifle is solid: with the magazine out there is no magazine well to
  look into, and the bolt slides over a flat pocket. The reticle is painted
  on the rear lens, not projected, so it does not stay on target as the eye
  moves.

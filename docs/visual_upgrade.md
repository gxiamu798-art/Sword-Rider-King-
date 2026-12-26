# Visual Upgrade — Phase 1 (Godot 4.8 / MEIZU 18 Pro)

**Visual direction:** original-anime arena structure + modern stylized 3D rendering. Keep the recognizable *Iron Armored Beetle / 斗刃王* competition presentation: a readable battle floor, strong arena identity, audience/stadium framing, and blade-aura clashes. Do not turn the scene into a photorealistic road-racing track or a generic dark neon arena.

**Scope:** implementation checklist for the first visual pass only. This document does not authorize edits to production files. Arena geometry/physics redesign, circular-boundary migration, full crowd simulation, day/night variants, and GLB model rebuild are later phases.

**Target device:** MEIZU 18 Pro, Snapdragon 888 / Adreno 660, Android 13, landscape, target 120 FPS. 120 FPS is a target to measure, not a guarantee. A 120 Hz display does not guarantee that the game sustains 120 rendered frames per second.

---

## 0. Verified project baseline and constraints

The current `main` branch was inspected before writing this checklist:

- `game/project.godot`: Godot 4.8; renderer is currently **GL Compatibility** for both desktop and mobile; 1920×1080 viewport; landscape; 60 physics ticks/s; ASTC/ETC2 VRAM compression import flag enabled.
- `game/scenes/training_arena.tscn`: one player and one opponent; one camera; HUD CanvasLayer.
- `game/scripts/arena.gd`: arena is procedurally built; rectangular play area is 90×60 units (`ARENA_HALF_X=45`, `ARENA_HALF_Z=30`); one shadow-casting DirectionalLight3D; ProceduralSkyMaterial; ambient color energy 0.55; Filmic tonemapper; disabled reflection source; simple flat floor, center ring/lines, boundary strips, three placeholder grandstand rows, four light towers.
- `game/scripts/vehicle_model.gd`: loads `res://assets/vehicles/longzhanqi.glb` if present; otherwise uses a procedural placeholder; current fallback aura is a single translucent orange torus.
- `game/scripts/hud.gd`: HUD is built procedurally from Controls and StyleBoxFlat; no dedicated UI theme resource is currently wired in the inspected scene.

**Important correction to the earlier generic proposal:** the project is not currently using Godot's Mobile renderer. Do not assume Mobile-renderer features or settings are active. First make a test export with the Mobile renderer, compare it on the target phone, and keep the current Compatibility build as a rollback/reference until the Vulkan build is verified.

Godot 4.8 describes Mobile as the renderer for newer mobile hardware using Vulkan/RenderingDevice, while Compatibility uses OpenGL and targets the broadest hardware range. Renderer switching can require scene/material adjustments. Mobile supports MSAA, FXAA and Glow; Mobile does not support SSAO. See references at the end.

---

## 1. Phase-1 visual acceptance goals

The first pass should make these differences immediately visible in a real phone screenshot:

1. Floor is no longer a single flat gray rectangle: it has a controlled dark graphite base, large-scale panel layout, clear competition markings, and subtle wear.
2. Arena has depth: grandstand tiers, rails, structural supports, scoreboard/LED panels, and light rigs form a coherent stadium silhouette.
3. Vehicle silhouette reads clearly against the floor and stands; material response separates red painted armor, silver metal, gold trim, rubber and emissive eyes.
4. Blade aura reads as an energy event with a core, structured wave and fading outer field; a clash is visibly stronger than an idle aura.
5. HUD looks like one designed product: consistent borders, spacing, typography, button states and combat bars.
6. No change to vehicle physics, collision, combat damage, energy rules, edge-out rules, respawn or AI behavior in this visual-only pass.

---

## 2. Rendering settings: recommended A/B profile

### 2.1 Renderer selection

**Profile A — current safe baseline**
- Keep `renderer/rendering_method="gl_compatibility"` and `renderer/rendering_method.mobile="gl_compatibility"`.
- Use this to capture the before/after baseline and retain a fallback APK.
- Compatibility has a smaller feature set. Do not design the new look around features it does not support.

**Profile B — preferred target-device experiment**
- In Project Settings > Rendering > Renderer, set the mobile rendering method to **Mobile** for the Android test build. Do not switch the desktop renderer unnecessarily.
- Confirm the Android export starts on MEIZU 18 Pro and that the runtime is actually using Vulkan/Mobile, not silently falling back to Compatibility.
- Keep a separate APK and benchmark record for each profile.
- If the Mobile build has visual regressions, driver errors, shader compilation stalls, or worse sustained frame pacing, revert the Android profile to Compatibility and optimize there before reconsidering.

The Snapdragon 888 / Adreno 660 is a suitable candidate for the Mobile-renderer test, but the project must prove it on the actual OS/driver combination. Do not infer successful Vulkan operation solely from the chipset name.

### 2.2 Initial settings to test

| Setting | Initial value | Notes / cost |
|---|---:|---|
| 3D MSAA | 2× | First quality test. Compare 4× only if GPU headroom remains. |
| FXAA | Off initially | Test separately in Mobile renderer; FXAA can soften fine HUD/texture detail. Do not stack every AA method. |
| TAA / FSR2 | Off | Not available in Mobile renderer in Godot 4.8. |
| Glow | Enabled, conservative | Threshold 1.0; intensity 0.35–0.55; strength 0.7–1.0 as initial tuning range. Keep emissive sources selective. |
| Tonemapper | Filmic initially | Current arena uses Filmic. Compare ACES only with side-by-side screenshots; choose one, not both. |
| Screen-space AO | Off | Mobile renderer does not support SSAO; avoid adding a costly AO substitute without measurement. |
| Volumetric fog | Off | Not supported in Mobile; not needed for this stylized stadium pass. |
| Directional shadow | On, one light only | Keep one shadow-casting sun/key light. |
| Omni/Spot shadows | Off | Stadium fixtures should be emissive meshes, not dozens of shadow-casting lights. |
| Physics tick rate | Keep 60 Hz | Do not raise physics frequency as a visual optimization. |
| Viewport baseline | 1920×1080 logical | Preserve current layout first; test render scale separately if GPU-bound. |

**Glow caution:** the current aura already uses alpha transparency and emission. Glow is a screen-space post-process and does not create actual bounced light. Start with low intensity. Do not make every boundary strip, scoreboard pixel, vehicle trim and HUD accent emissive.

**Render scale fallback:** only if the GPU frame time is over budget. Test 0.90 and then 0.85 3D render scale while keeping CanvasLayer/HUD at native resolution. Do not reduce resolution pre-emptively. Compare fine lines, vehicle edges, text and aura artifacts at the phone's normal viewing distance.

### 2.3 Lighting and WorldEnvironment

Keep the existing single DirectionalLight3D architecture.

Initial tuning range:
- Key/sun energy: **1.0–1.2** (current value 1.15; retain unless screenshot comparison proves otherwise).
- Directional shadow: enabled.
- Ambient source: keep a sky-based or color ambient setup; start ambient energy at **0.45–0.60** (current value 0.55).
- Ambient tint: neutral-cool, approximately RGB **(0.52, 0.56, 0.62)**; avoid blue tint so strong that red armor becomes purple.
- Reflection source: do not enable expensive real-time reflections globally. Use a small number of ReflectionProbe nodes only if the Mobile-renderer test shows a visible benefit.
- Background: retain ProceduralSkyMaterial for the first pass; adjust top/horizon/ground colors to separate the stadium silhouette from the sky.
- Tonemapping: Filmic baseline; ACES is an A/B art decision, not an automatic quality upgrade.

Shadow settings:
- One DirectionalLight3D with shadow enabled.
- Start directional shadow size at **2048** if the selected renderer exposes the setting and the GPU benchmark permits it; compare **1024** as the performance fallback.
- Keep shadow distance/coverage tight around the arena and camera view; avoid spending shadow-map resolution on unseen outer scenery.
- No shadow casting on tiny bolts, distant crowd silhouettes, LED panels or particle debris.
- If the frame-time cost is high, keep the main vehicle/arena contact shading readable through material contrast rather than adding more shadow-casting lights.

Performance cost: key light + one directional shadow = medium; ambient color and sky = low; many shadowed spotlights = high and explicitly out of scope.

---

## 3. Material system and numerical starting values

Use StandardMaterial3D or ORMMaterial3D for opaque hard-surface assets. Values below are art-direction starting points, not measured physical constants.

| Surface | Metallic | Roughness | Extra |
|---|---:|---:|---|
| Graphite arena armor plate | 0.55–0.75 | 0.55–0.72 | Dark neutral base; broad panel variation |
| Brushed silver trim | 0.75–0.95 | 0.28–0.42 | Directional brushed normal detail |
| Red painted vehicle armor | 0.20–0.45 | 0.30–0.42 | Clearcoat 0.25–0.45 if available |
| Gold trim / emblem | 0.75–0.90 | 0.25–0.38 | Keep gold localized |
| Rubber / tire | 0.0–0.05 | 0.82–0.95 | Normal detail for tread |
| Painted arena markings | 0.05–0.20 | 0.55–0.75 | Slight wear, no mirror finish |
| LED panel face | 0.0–0.15 | 0.35–0.55 | Emission only on graphic pixels |

Material rules:
- Prefer opaque materials. Use alpha blending only where translucency is visually necessary.
- Reuse shared material resources; do not instantiate a unique material for every repeated bolt/seat/light.
- Use one ORM texture where practical: R = AO, G = roughness, B = metallic (confirm the export convention used by the authoring tool).
- Keep specular at its default unless a specific asset requires a deliberate exception.
- Do not use a normal map to disguise poor geometry on the vehicle's main silhouette.

Texture sizes:
- Arena tiling base-color/normal/ORM: start at **1024×1024** seamless tiles; allow **2048×2048** only for a large close-up hero surface if the 1024 test visibly blurs.
- Vehicle hero textures: **1024 or 2048** per material set, not one 4K map per component.
- Small decals / labels: 256–512 atlas.
- Crowd/advertisement/scoreboard: atlas textures, typically 512–1024 depending on visible screen size.
- Generate mipmaps for 3D textures.
- For Android, test ASTC import (6×6 as a quality/size starting point; 8×8 if memory/bandwidth requires it) and confirm no block artifacts on thin markings or normal maps. Keep an ETC2-compatible fallback if the actual export/device path requires it.
- Do not use lossy VRAM compression on very small text, fine logo edges or HUD icon atlases without checking the result.

Godot's 3D image import can enable mipmaps and VRAM compression when Detect 3D is used. Godot documents VRAM compression as useful for bandwidth-limited GPUs, but compression quality must be inspected. References below.

---

## 4. Arena floor: texture and geometry recipe

The existing arena is procedurally built as a 90×60 rectangular floor with a simple flat material, a center torus/line, boundary strips and a few decorative boxes. Phase 1 must preserve its **existing physical footprint and boundary logic**. Do not visually switch to a circular platform in this PR/phase.

### 4.1 Floor visual layers

1. **Base slab:** dark graphite / blue-gray armored composite. Use one opaque material and a seamless 1K tile.
2. **Panel layout:** large 4–8 m visual panel modules, subtle seams, occasional access plates and bolts. Use a single atlas or merged static mesh; avoid one node per screw.
3. **Competition graphics:** center emblem/mark, start/sector markings, edge warning stripes, lane/zone numbers. Use a decal atlas or thin coplanar meshes with a deliberate small Y offset to avoid z-fighting.
4. **Wear layer:** tire arcs, scuffs, scratches, and faded paint. Use a few large decal meshes/atlas regions. Keep wear low contrast; it must not compete with vehicle silhouettes or the combat HUD.
5. **Boundary strip:** retain the current boundary locations and dimensions until physics and AI boundary logic are intentionally redesigned. Improve its material and emissive pulse only; do not move it.

### 4.2 Authoring guidance

- Create a seamless tile set: BaseColor, Normal, ORM. Use physically plausible scale; panel seams should not look like tiny pixel noise at the camera's actual distance.
- Use a separate decal atlas for center logo, zone lettering, warning stripes and tire marks.
- Avoid baking the entire arena into one giant unique texture; tiling plus decals gives better texel density and easier iteration.
- Avoid z-fighting: set decals slightly above the slab or use a decal system supported by the selected renderer; test at shallow camera angles.
- Keep floor material opaque. Alpha-blended dirt overlays over the entire arena will increase overdraw.
- If adding geometry for seams, combine static pieces or use MultiMesh for repeated elements.

Performance cost: base material/tiling texture = low; normal + ORM reads = low-to-medium; many layered transparent decals = medium-to-high; large numbers of independent MeshInstance3D nodes = CPU/scene-management overhead.

---

## 5. Grandstand and stadium-detail pass

Keep the current rectangular competition footprint. Upgrade the existing three placeholder rows into a readable stadium silhouette without a full crowd simulation.

Checklist:
- Build **4–6 visible seating tiers** on the long sides first; end-side stands can be shorter.
- Add a clear lower retaining wall, upper rail, repeated support ribs and a roof/light truss silhouette.
- Add one large central scoreboard or pair of score panels outside the play boundary.
- Add a small number of sponsor/competition LED boards as textured planes; use a shared atlas.
- Use a few large architectural light fixtures. Their faces glow; they do not cast real-time shadows.
- Crowd: use static low-poly audience clusters, impostor cards or repeated MultiMesh instances. Avoid individual animated skeletons in phase 1.
- Keep crowd colors grouped into broad patches; individual high-contrast tiny faces read as noise at the chase-camera distance.
- Use LOD or hide far detail outside the camera's useful range.
- Keep all new structures outside the current vehicle movement/edge-out area and outside camera collision paths.

Suggested organization (names are examples, not required API):
- `Arena/Architecture/Grandstand_N`
- `Arena/Architecture/Grandstand_S`
- `Arena/Architecture/RoofTruss`
- `Arena/Displays/Scoreboard`
- `Arena/Displays/LED_Boards`
- `Arena/Lighting/FixtureMeshes`
- `Arena/Decals/FloorGraphics`

Performance cost:
- Static merged architecture = low-to-medium.
- MultiMesh crowd/bolts = low-to-medium.
- Hundreds of independent animated crowd nodes = high; out of scope.
- Emissive unlit boards = low; many real-time shadowed spotlights = high.

---

## 6. Blade aura and collision VFX: three-layer specification

The existing `vehicle_model.gd` fallback aura is one translucent orange torus. Upgrade the effect to a layered, readable energy-blade presentation while preserving the existing combat values and aura activation logic.

### Layer A — inner energy core
- Shape: compact ring/elliptical band aligned to the BladeRotor plane; use a mesh or simple shader.
- Color: warm orange-gold core, with a bright pale center edge.
- Material: unshaded; emission enabled; minimal/no alpha blending if an opaque/additive-looking mesh can achieve the look.
- Initial intensity: emission multiplier **1.2–1.8**.
- Motion: subtle rotation/pulse, not rapid flashing.
- Purpose: make the blade's active state readable even in daylight.

### Layer B — structured shockwave
- Shape: thin expanding ring or short curved wave segments, not a featureless sphere.
- Color: orange-gold with a restrained white-hot leading edge.
- Material: additive or alpha blend depending on sorting result; use a shader with a simple radial/angle mask.
- Lifetime: **0.18–0.30 s** for a clash/impact pulse.
- Expansion: approximately **1.0× to 1.35×** initial radius, then fade.
- Trigger: only from the existing valid aura/clash/impact event. Do not invent extra clashes or damage events for visuals.

### Layer C — outer field / fading distortion
- Shape: sparse arc fragments, short streaks or a thin transparent shell around the wave.
- Color: low-saturation amber/orange; opacity visibly below the core.
- Lifetime: **0.25–0.45 s**.
- Use few particles and short trails; cap simultaneous effect instances.
- If screen-space distortion is unavailable or too costly, use mesh-based refraction-like bands/UV distortion rather than a full-screen effect.
- Do not render a large full-screen transparent quad for every aura.

### Clash event
- At the instant of a confirmed clash: brief core flash, two opposing wave fronts compressing at the contact point, then a short outward ring.
- Use a short camera impulse (roughly **0.06–0.12 s**), scaled by the already-computed impact strength.
- Small collision: a few short sparks and no large camera shake.
- Heavy collision: stronger but brief sparks/flash and a stronger camera impulse.
- Debris particles must be capped and short-lived; no persistent particle accumulation.
- Visual events must subscribe to existing combat events. They must not alter damage, aura power, energy drain, blade durability, collision response, or match result.

### Transparency/performance rules
- Transparent/additive effects are fill-rate sensitive. Keep them close to the vehicle/contact region and limit overlapping screen area.
- Avoid multiple full-size transparent meshes stacked over each other.
- Prefer opaque core geometry plus one translucent wave and sparse particles over three large alpha shells.
- Use unshaded materials for the energy effect; avoid expensive per-pixel lighting.
- Test effect overlap when both cars clash near the camera.
- Add a hard cap for simultaneous sparks/impact effects and ensure they are freed/recycled after their lifetime.

Performance cost: core = low; one localized wave = medium; outer shell + particles = medium; full-screen distortion, large overlapping alpha shells or many lights = high and out of scope.

---

## 7. HUD visual polish checklist

HUD is currently built procedurally in `hud.gd`. Phase 1 should change appearance only, not touch input handling or button action semantics.

- Use one shared visual system: dark translucent panel, consistent 1–2 px border, one accent color per player, and one warning color.
- Keep text high-contrast and readable on both bright floor and dark stands; add a subtle shadow or dark backing where needed.
- Use one typography scale for title, speed, combatant name, status and button labels.
- Give buttons consistent normal / pressed / disabled states. Pressed feedback should be visible without changing hitboxes.
- Energy bar and hull bar should have distinct colors and clear low-value warning thresholds.
- Avoid excessive bloom on UI; keep the HUD crisp and at native canvas resolution.
- Do not put 3D Glow on CanvasLayer elements unless there is a measured, deliberate reason.
- Keep touch target dimensions and screen-safe margins unchanged unless separately tested on the phone.

Performance cost: mostly low; avoid per-frame recreation of StyleBox/Texture resources and avoid animated full-screen UI overlays.

---

## 8. Required benchmark and validation protocol

### 8.1 Before/after capture matrix

Use the same phone, display refresh setting, screen brightness, APK build mode, camera position, arena, and test sequence for both baseline and upgraded build.

Capture:
1. Idle arena / no aura.
2. Both vehicles moving.
3. Blade aura active on one vehicle.
4. Simultaneous aura clash.
5. Heavy collision with sparks and camera impulse.
6. Vehicle near each of the four arena edges (to ensure visual changes did not obscure the boundary).
7. HUD in normal and low-hull/low-energy states.

### 8.2 Frame-time targets

At 120 FPS the total frame budget is **8.33 ms**. Measure CPU and GPU frame time separately where possible; do not infer performance from FPS alone.

Record:
- Average FPS.
- 1% low FPS.
- 0.1% low if the profiler supports it.
- Worst frame time / frame-time spikes.
- CPU frame time and GPU frame time.
- RAM usage and texture memory if available.
- Device temperature and FPS after sustained play.

Suggested acceptance gate for the first pass:
- No crash, renderer error, missing shader/material, or visual fallback on target device.
- No sustained frame-time regression versus the baseline in the same scene.
- Aim for 120 FPS in the idle/light-combat test; during simultaneous clash, avoid long drops and keep frame pacing stable. If 120 cannot be sustained after 15–20 minutes, report the measured stable rate honestly rather than hiding it.
- Run a **20-minute thermal soak** with repeated driving, blade activation and clashes. Record initial and final FPS/temperature.
- Check for memory growth after at least 10 repeated matches or repeated clash bursts.
- Verify that the existing combat, edge-out, respawn and AI tests remain unchanged and pass after visual changes.

### 8.3 Isolation tests

Change one category at a time:
1. Renderer profile (Compatibility vs Mobile).
2. MSAA.
3. Shadow resolution.
4. Glow.
5. Floor textures.
6. Stadium detail.
7. Aura layers.
8. HUD.

This makes regressions attributable. Do not change renderer, lighting, textures and effects in one unmeasured commit.

### 8.4 What to report with the implementation

- Device model / Android build / Godot version / renderer actually used.
- APK resolution and display refresh rate.
- Baseline and upgraded average FPS, 1% low and worst frame time.
- Whether thermal throttling occurred during the 20-minute test.
- Screenshots for the seven capture states above.
- Any visual or performance trade-offs.
- Confirmation that no gameplay logic, collision geometry, damage, energy, AI or match rules were changed.


---

## 11. Asset sourcing policy — use real assets, not code-only substitutes

**User requirement:** do not replace the arena, stands, audience, props, or visual effects with crude code-generated primitives. Use a deliberate mix of free AI-generated assets, permissively licensed asset libraries, and properly licensed open-source project references. Procedural geometry remains acceptable for simple collision/debug helpers, layout scaffolding, or effects that genuinely need runtime animation; it is not the default substitute for authored art.

### 11.1 Preferred source catalogue

| Asset need | Preferred source | What to search/download | License / conditions |
|---|---|---|---|
| Arena floor PBR | [Poly Haven](https://polyhaven.com/textures), [ambientCG](https://ambientcg.com/) | dark concrete, painted metal, brushed steel, rubber, paving/industrial floor; BaseColor + Normal + Roughness/Metallic/AO | Poly Haven assets are CC0. ambientCG assets are CC0. No attribution required by the license; keep source records anyway. |
| HDRI / sky lighting | [Poly Haven HDRIs](https://polyhaven.com/hdris), [ambientCG HDRIs](https://ambientcg.com/list?category=HDRI) | overcast studio, soft daylight, stadium-like environment, sunset/twilight; choose a lighting HDRI, not necessarily a visible background | Both libraries publish assets under CC0. HDRIs can be used for environment lighting; do not assume a dramatic HDRI is automatically the right visible anime sky. |
| Arena architecture / props | [Poly Haven Models](https://polyhaven.com/models), [Kenney Assets](https://kenney.nl/assets) | railings, barriers, industrial lights, trusses, stairs, modular architecture, screens, seating props | Poly Haven models are CC0. Kenney packs are generally published as CC0, but verify the exact asset pack's license/readme before import; retain its pack page and license file. |
| Crowd / spectators | Kenney packs where suitable; Poly Haven models for individual static figures/props; original AI-generated low-poly crowd clusters | seated/standing audience groups, crowd silhouettes, flags, banners, seat rows | Verify each downloaded asset's own license. Do not assume a crowd model is CC0 just because the hosting site has other CC0 content. AI-generated outputs follow the generator plan/terms and source-image rights (see 11.3). |
| VFX textures | [ambientCG](https://ambientcg.com/) for surface masks/noise; [Poly Haven](https://polyhaven.com/textures) for suitable CC0 surface maps; original hand-authored or AI-generated 2D masks for energy arcs, radial bursts, sparks and streaks | seamless noise, grunge masks, emissive streak masks, radial gradients, impact decals | ambientCG and Poly Haven assets are CC0. AI outputs require checking the exact tool/plan terms. Avoid downloading random VFX packs without an asset-level license. |
| Open-source implementation references | [Godot demo projects](https://github.com/godotengine), [Godot Asset Library](https://godotengine.org/asset-library/asset) and selected GitHub projects | MultiMesh crowd instancing, LOD, shader techniques, particle pooling, arena scene organization, mobile rendering examples | A public GitHub repository is not automatically open-source. Inspect the repository LICENSE and any asset-specific licenses. Reuse code/assets only within the stated license; if no license is present, treat it as “all rights reserved” and use it for study only. |

Official license references:
- Poly Haven license: https://polyhaven.com/license — all site assets (HDRIs, textures and models) are CC0.
- ambientCG license: https://ambientcg.com/license — site assets are CC0, including commercial use.
- Kenney support/license information: https://kenney.nl/support — check the individual pack page and included license/readme; do not infer a pack's license from a search result or from another pack.
- Creative Commons CC0: https://creativecommons.org/publicdomain/zero/1.0/
- Creative Commons Attribution 4.0: https://creativecommons.org/licenses/by/4.0/

### 11.2 Asset shortlist by Phase-1 production task

**A. Ground / floor**
- Start with one CC0 industrial concrete or painted-metal PBR set from ambientCG or Poly Haven.
- Add a second CC0 material only for selected service panels or metal trims; avoid mixing many unrelated photo-scanned surfaces.
- Create original competition logos, lane numbers and warning graphics as project-owned decals. Do not use a third-party brand logo as a placeholder.
- Download 1K or 2K maps for the phone build; retain higher-resolution originals outside the runtime package if needed for later baking.

**B. Sky / lighting**
- Download one soft daylight or overcast HDRI from Poly Haven or ambientCG for lighting reference/A-B tests.
- Keep the stylized arena sky/background authored to match the anime direction. The HDRI is a lighting asset, not a mandate to replace the original visual identity with a photorealistic panorama.
- If the selected renderer/device path does not support the desired HDRI workflow efficiently, bake lighting/reference colors in Blender and use a simpler Godot sky.

**C. Stands / spectators**
- Prefer authored modular stand sections, railings, stairs, roof trusses, seats, spotlights and scoreboard props from CC0 libraries or original AI-generated models.
- Build the visual silhouette from actual authored modular assets; use instancing/merged static meshes for repetition.
- Crowd can be represented by authored low-poly crowd clusters, licensed crowd models, or original AI-generated groups. For distant tiers use low-detail silhouettes/cards. Do not create hundreds of individually animated high-poly people in Phase 1.
- Keep AI-generated crowd faces generic and small at gameplay camera distance; inspect for malformed geometry, merged bodies, inconsistent scale and broken UVs before use.

**D. Blade aura / collision VFX**
- Use original project-authored radial masks, arc masks and energy streaks, or generate them with an AI image tool whose output terms allow the intended use.
- For the three-layer effect, use separate texture inputs: (1) inner-core gradient/noise mask, (2) structured ring/arc mask, (3) sparse outer streak/particle mask.
- Use CC0 noise/grunge textures from ambientCG or Poly Haven only as subtle breakup/noise inputs, not as a substitute for the distinctive blade-energy artwork.
- Never assume an image found through a search engine is free to use. Confirm its source page and license.

### 11.3 AI-generated assets — rights and quality gate

AI generation is an approved asset-production route, but **the tool name alone does not determine the license**. Save the exact terms that applied on the generation date.

Examples of current provider terms to illustrate why this check matters:
- Meshy states that Free-plan generated models are under CC BY 4.0 and require attribution; paid-plan private outputs have different rights. Check the generation plan and current terms for each model: https://help.meshy.ai/en/articles/16102098-can-i-use-meshy-assets-commercially
- Tripo's terms distinguish free outputs and paid content; free outputs may be public and broadly reusable, while paid content has different ownership/privacy treatment. Check the current Terms and the actual generation mode before relying on exclusivity: https://www.tripo3d.ai/terms

These are examples, not endorsements or a claim that every free tier is suitable for this project.

AI asset rules:
1. Prefer original prompts and project-created concept art. Do not upload copyrighted anime screenshots, another artist's character sheet, trademarked logos, or third-party models unless the project has the necessary rights.
2. Do not prompt an AI service to reproduce an existing copyrighted character/model exactly. For this fan-project context, distinguish original arena props and generic spectators from protected character/vehicle designs; obtain appropriate rights for any protected source material used.
3. For each generated asset, record the provider, model/tool version if shown, account plan, generation date, output license/terms URL, prompt/reference provenance, and required attribution.
4. Check whether the generated result is private, public, CC BY, CC0, or governed by another platform license. “Free download” is not a license.
5. Inspect and clean the output in Blender: scale, origin, transforms, normals, topology, UVs, material slots, texture paths, polygon count, and GLB export. AI output is a starting asset, not automatically game-ready.
6. For mobile, simplify generated meshes, bake detail into normal maps where appropriate, use texture atlases, and create LODs. Do not import a raw high-poly generation directly into the Android build.
7. Do not claim exclusive ownership or copyright in an output unless the generator terms and applicable law support that claim.

### 11.4 Open-source project reuse rules

Use open-source projects first as **implementation references** for:
- MultiMesh crowd instancing and static batching.
- LOD and visibility-range setup.
- Mobile-friendly shader and particle techniques.
- Arena/stadium scene organization.
- Pooling and lifetime management for impact particles.
- Godot 4.x material, import and export settings.

Before copying code, shaders, textures, meshes, sounds or scenes:
- Inspect the repository's root LICENSE and any nested asset license/readme.
- Check whether the license applies to code only or also to bundled art/audio.
- Preserve required copyright/license notices.
- For MIT/BSD/Apache code, include the required notices; Apache-2.0 also has NOTICE/patent terms to observe.
- For GPL/AGPL or other reciprocal licenses, do not copy into the game until compatibility and distribution obligations have been reviewed.
- For CC BY assets, record creator, title, source URL, license URL and modifications; provide attribution in the game's credits and/or bundled THIRD_PARTY_NOTICES.md.
- For CC BY-SA assets, check ShareAlike obligations before modifying or distributing.
- If no explicit license is provided, do not copy or ship the asset/code. A public repository, GitHub visibility, or “free” label does not grant reuse permission.

### 11.5 Required asset manifest in the repository

When assets are actually imported in a later implementation PR, add or update an asset manifest (suggested path: `docs/asset_licenses.md` or `assets/THIRD_PARTY_NOTICES.md`). Do not create placeholder entries for assets that have not been selected/downloaded.

Each entry must include:
- In-game asset name and repository path.
- Source library / creator / exact asset page URL.
- Exact license identifier and license URL (e.g. CC0 1.0, CC BY 4.0, MIT).
- Download or generation date.
- Modifications made (resize, compression, retopology, recolor, atlas, LOD, etc.).
- Required attribution text, if any.
- For AI assets: provider, plan, tool/model version if available, generation date, applicable terms URL, and source-image rights confirmation.

Keep the original license/readme file alongside downloaded asset packs where practical. The manifest is the auditable record; “free asset” is not sufficient metadata.

### 11.6 Phase-1 asset acceptance checklist

Before an asset is merged into the game:
- [ ] It has a verified source page and a license compatible with the intended distribution.
- [ ] Its license/attribution data is recorded in the asset manifest.
- [ ] It is not a copyrighted anime screenshot, unlicensed fan model, trademarked logo or unknown-source download.
- [ ] It matches the original-anime + modern-rendering direction rather than generic photorealistic racing art.
- [ ] It has been inspected in Blender/Godot for scale, UVs, normals, materials and visual artifacts.
- [ ] Texture dimensions/compression and mesh complexity are appropriate for MEIZU 18 Pro.
- [ ] It does not introduce unnecessary transparent layers, real-time shadow casters or excessive draw calls.
- [ ] It is tested in the actual Android export, not only in the desktop editor.


---

## 9. Explicitly deferred (not Phase 1)

- Replacing the rectangular arena with a circular arena.
- Changing arena edge-out geometry or the 0.25 s out-of-bounds rule.
- Changing AI boundary prediction or respawn placement.
- Full animated audience, crowd simulation or stadium audio system.
- Dynamic day/night cycle, weather, volumetric lighting or real-time global illumination.
- Full rebuild of the Longzhanqi GLB, new topology, new rig or new wheel/blade hierarchy.
- New combat logic, aura-power logic, collision damage or camera/gameplay physics changes.

These should be separate changes after the current穿模/重生 and AI work is stable.

---

## 10. Official technical references (Godot 4.8)

- Renderer comparison and feature matrix: https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html
- StandardMaterial3D: https://docs.godotengine.org/en/4.8/classes/class_standardmaterial3d.html
- Image import / mipmaps / VRAM compression: https://docs.godotengine.org/en/4.8/tutorials/assets_pipeline/importing_images.html
- Godot GPU optimization: https://docs.godotengine.org/en/4.8/tutorials/performance/gpu_optimization.html
- Godot 4.8 system requirements: https://docs.godotengine.org/en/4.8/about/system_requirements.html

**Final implementation rule:** Phase 1 is a visual-only pass. Preserve the existing arena footprint and all gameplay contracts. Prefer measurable material, lighting, geometry batching and localized VFX improvements over expensive global post-processing.

# Abyssal Kitchen v0.38.0 — Procedural & SVG Asset Audit & Replacement Report

**Version:** `0.38.0`  
**Audit Scope:** Full repository scan of `.svg` vector files, ASCII-art bitmap sprites, procedural polygon/primitive stand-ins, and `Image.create()` runtime textures across `game/`, `project.godot`, and `export_presets.cfg`.  
**Outcome:** **0 `.svg` files remain in the repository**; all temporary SVG, ASCII-bitmap, and crude primitive-drawn prop/projectile/familiar/flora/VFX assets identified in the v0.38.0 audit have been replaced with hand-painted commercial RGBA PNG assets under `game/art/v38/`.

---

## 1. Replaced in v0.38.0 (Commercial Hand-Painted RGBA Assets)

### 1.1 Application Icon (SVG Elimination)
| Legacy Asset (Removed) | Commercial Replacement (`game/art/v38/`) | Dimensions | Wiring |
| :--- | :--- | :--- | :--- |
| `game/assets/mark.svg` (+ `.import`) — **Deleted** | `game/art/v38/app_icon_abyssal_kitchen.png` | `256×256` RGBA | `project.godot` (`config/icon`, `config/version="0.38.0"`), `export_presets.cfg` (Windows & macOS `application/icon`, `0.38.0` / `0.38.0.0`) |

### 1.2 Props & Cross-Stream Handoff Assets (`game/art/v38/props/`)
| Replaced Procedural / ASCII Asset | Commercial Replacement PNG | Dimensions | Target Script / Consumer |
| :--- | :--- | :--- | :--- |
| Procedural brass sphere + lines in Survey Lantern Drone | `lantern_drone_body.png` | `128×128` RGBA | `game/world/survey_orb.gd` (cross-stream handoff) |
| Procedural concentric circles searchlight lens | `lantern_drone_lens.png` | `64×64` RGBA | `game/world/survey_orb.gd` (cross-stream handoff) |
| Procedural downward cyan thruster line | `lantern_drone_thruster.png` | `64×64` RGBA | `game/world/survey_orb.gd` (cross-stream handoff) |
| Procedural `draw_rect` gunmetal/brass showcase cabinet | `camp_vitrine_back.png` | `128×160` RGBA | `game/art/surface.gd` (cross-stream handoff) |
| Procedural diagonal `draw_line` glass reflection | `camp_vitrine_glass.png` | `128×160` RGBA | `game/art/surface.gd` (cross-stream handoff) |
| Static brazier sprite + procedural plinth alignment | `hearth_brazier.png` | `128×128` RGBA | `game/world/hearth.gd` (`_beacon()`) |
| 40×40 procedural pixel-stamped `_bake()` rock reliefs | `cavern_bloom.png` | `128×128` RGBA | `game/world/cavern_bloom.gd` (`motif()`, `plant()`) & `game/world/wild_root_art.gd` (`_bud()`) |
| Procedural `_strand()` stick-line sea kelp | `reef_kelp.png` | `128×128` RGBA | `game/world/reef_kelp_art.gd` (`_strand()`, `_bed()`, `_port()`, `_lane()`) |
| 18×17 ASCII-art `SHELL` bitmap array | `reef_conch_shell.png` | `96×96` RGBA | `game/world/reef_kelp_art.gd` (`_shell()`) |
| Procedural mossy root plinth bars & cradle | `wild_root.png` | `128×128` RGBA | `game/world/wild_root_art.gd` (`_root_plinth()`, `texture()`) |
| 29×26 ASCII-art `SPOTS` cool mushroom cap | `wild_root_cap_cool.png` | `128×128` RGBA | `game/world/wild_root_art.gd` (`_cap_texture(false)`) |
| 29×26 ASCII-art `SPOTS` warm mushroom cap | `wild_root_cap_warm.png` | `128×128` RGBA | `game/world/wild_root_art.gd` (`_cap_texture(true)`) |
| Procedural `draw_circle` rising air bubbles | `air_bubble_cluster.png` | `128×128` RGBA | `game/world/air_art.gd` (`vent()`, `corpse()`, `texture()`) |
| Procedural `draw_rect` basalt/cyan vent pipes | `air_vent_nozzle.png` | `128×128` RGBA | `game/world/air_art.gd` (`vent()`) |

### 1.3 Boss Projectiles, Boss Familiars & Combat VFX (`game/art/v38/vfx/`)
| Replaced Procedural / ASCII Asset | Commercial Replacement PNG | Dimensions | Target Script |
| :--- | :--- | :--- | :--- |
| Procedural 6-dot `_spore()` polygon/circle cluster | `proj_spore.png` | `96×96` RGBA | `game/art/warden_projectile_art.gd`, `game/world/warden_wave_art.gd` |
| Procedural `_wing()` polygon dart | `proj_wing.png` | `96×96` RGBA | `game/art/warden_projectile_art.gd` |
| Procedural 24-vertex `_clock()` cog polygon | `proj_clock.png` | `96×96` RGBA | `game/art/warden_projectile_art.gd`, `game/world/warden_wave_art.gd` |
| Procedural `_shell()` spiral & facet spikes | `proj_shell.png` | `96×96` RGBA | `game/art/warden_projectile_art.gd`, `game/world/warden_wave_art.gd` |
| Procedural 8-vertex `_stone()` rock polygon | `proj_stone.png` | `96×96` RGBA | `game/art/warden_projectile_art.gd` |
| Procedural `draw_line` + circle `bone` club | `proj_bone.png` | `96×96` RGBA | `game/art/warden_projectile_art.gd` |
| Procedural `_facet()` prismatic liquid spearhead | `proj_prism.png` | `96×96` RGBA | `game/art/warden_projectile_art.gd` |
| 16×12 ASCII-art `LANTERN` familiar bitmap | `familiar_lantern.png` | `128×96` RGBA | `game/world/warden_familiars.gd` (`_body()`) |
| 16×12 ASCII-art `CARAPACE` familiar bitmap | `familiar_carapace.png` | `128×96` RGBA | `game/world/warden_familiars.gd` (`_body()`) |
| 16×12 ASCII-art `SIPHON` familiar bitmap | `familiar_siphon.png` | `128×96` RGBA | `game/world/warden_familiars.gd` (`_body()`) |
| 16×12 ASCII-art `SHARD` familiar bitmap | `familiar_shard.png` | `128×96` RGBA | `game/world/warden_familiars.gd` (`_body()`) |
| Procedural triangle `_muzzle()` flash | `muzzle_flash.png` | `128×128` RGBA | `game/art/weapon_fx.gd` (`_muzzle()`) |
| Procedural polygon pulse/pellet/rail arrowheads | `vfx_energy_bolt.png` | `128×64` RGBA | `game/art/weapon_fx.gd`, `game/art/flight_fx.gd`, `game/world/warden_wave_art.gd` |
| Procedural layered `draw_circle` scatter bomb | `vfx_bomb_core.png` | `96×96` RGBA | `game/art/flight_fx.gd` (`ball()`) |
| Procedural layered `draw_circle` + dotted orbit orb | `vfx_orb_spark.png` | `96×96` RGBA | `game/art/flight_fx.gd` (`ball()`, `whip()`, `burst()`) |
| Static baked cauldron fire | `hearth_flame.png` | `128×128` RGBA | `game/world/hearth.gd` (`_beacon()`, dual-layer animated cyan/gold) |
| Procedural stacked `draw_rect` / `draw_line` beam shaft | `laser_core.png` | `64×256` RGBA | `game/world/warden_laser.gd` (`_core()`) |
| Procedural arc-only shockwave / impact rings | `shockwave_ring.png` | `160×160` RGBA | `game/world/warden_wave_art.gd`, `game/world/warden_laser.gd`, `game/art/weapon_fx.gd`, `game/art/flight_fx.gd`, `game/world/hearth.gd` |

### 1.4 Parallel v0.38.0 Commercial Asset Streams (Verified Present)
- **96 Achievement Medals Atlas:** `game/art/v38/medals/medals_v38_atlas.png` (replaces procedural achievement badge shapes in `game/field/artwork.gd` / `banner.gd`).
- **Camp Training Dummies:** `game/art/v38/dummies/dummy_light.png`, `game/art/v38/dummies/dummy_heavy.png` (camp combat testing props).

---

## 2. Verified Already Commercial (Pre-v0.38.0 Production Art)

All major gameplay, world, character, and UI visual suites were audited and confirmed to be backed by formal commercial PNG atlases and Live2D skeletal rigs:
- **S1–S5 Underground Mechanisms & 15 Relays:** `game/art/v23/mechanisms/` (part of 419 PNGs in `game/art/v23/`).
- **Lifeboats, Bridges & 4 Boundary Seals (v0.37.0):** `game/art/v37/props/` (7 PNGs) & `game/art/v37/tiles/` (4 PNGs).
- **Winch, Abyssal Shop, Camp Props & Stylized Splash (v0.34–v0.36):** `game/art/v34/` (5 PNGs), `game/art/v35/` (3 PNGs), `game/art/v36/` (9 PNGs), `game/art/v23/props/`.
- **5 Starliner Ships & Hulls:** `game/art/hulls/` (11 PNGs) & `game/art/v23/ships/`.
- **Chef, Guard, Visitor, Keeper & 16 Boss/Monster Live2D Rigs:** `game/art/v23/chef/`, `game/art/v23/monster_rigs/`, `game/art/v23/creatures/`, `game/art/v23/visitors/`, `game/art/keepers/` (121 PNGs), `game/art/visitors/` (32 PNGs), `game/art/cast/` (3 HD atlases).
- **64 Gems, Dishes, Weapons, Diner & Protection Icons:** `game/art/v23/gems/`, `game/art/v23/dishes/`, `game/art/v23/diner/`, `game/art/v23/ui/`, `game/art/protection/` (6 PNGs), `game/field/images/` (11 PNGs), `game/art/strata/` (9 PNGs), `game/art/side/` (12 PNGs).

---

## 3. Intentional Runtime / Dynamic Graphics (Not Temporary Art)

The following `Image.create()` / vector-draw pipelines were audited and confirmed to be **intentional dynamic simulation, procedural terrain synthesis, or UI layout graphics**, NOT temporary placeholder art:
- **Fog-of-War & Minimap / Radar Charts:** `game/world/dive_view.gd` (R8 dynamic visibility texture), `game/world/undersky_sight.gd` (real-time underground radar bitmap), `game/world/survey_ink.gd` (expedition map parchment & dynamic trail plotting), `game/world/echoes.gd` (sonar echo field), `game/world/gate_etching.gd` (dynamic rune carving trace).
- **Real-Time Physics & Environmental Simulation:** Rope catenary curves, dynamic rain/snow streaks, weapon aim sightlines, clipped wall-stopped laser/ray trails (`weapon_fx.gd`, `flight_fx.gd`, `warden_laser.gd`), and seamless periodic scrolling mist (`air_art.gd` `_sheet()`).
- **Procedural Terrain Weathering & Strata Substrate Synthesis:** `game/world/cavern_atlas.gd`, `game/world/cavern_sculpt.gd`, `game/world/cavern_finish.gd`, `game/world/weathering.gd`, `game/world/loose_strata.gd`, `game/field/ruin_arch.gd`, `game/field/ruin_frame.gd` (runtime tileable rock weathering, strata extrusions, and sediment blending).
- **Cosmic Shader / Gradient Masks & UI Dividers:** `game/space/cosmos.gd` (960×540 nebula texture cache), `game/space/planet.gdshader`, parchment UI divider lines, and radial soft-light falloff caches (`interior.gd`, `gem_flare.gd`, `shop_art.gd`, `opening_ink.gd`, `dive_instruments.gd`).
- **Legacy Unit-Test Fallback & Atlas Slicers:** `game/art/cast_rig.gd` (retained only for pixel-contract test fallback; live runtime uses HD 4× atlases), `game/field/artwork.gd` (atlas tile slicer).
- **Small Procedural Accents Retained for Simulation Coupling:** `game/world/grove_art.gd`, `game/world/warden_plumes.gd`, `game/world/warden_shell_art.gd`, `game/world/gate_finale_ink.gd` (biome-parameterized animated accents tightly coupled to bone sockets / spline curves; candidate for optional future art pass if desired).

---

## 4. Unused Legacy Dead Files Noted

Verified via repository-wide `rg` (zero references across `game/`, `tests/`, and `tools/`):
1. `game/art/field_winch.gd` (128 lines) — unreferenced legacy winch renderer (superseded by commercial `game/art/v35/props/` & active winch rendering).
2. `game/world/warden_lanes.gd` (263 lines) — unreferenced legacy boss lane visualizer (superseded by `warden_wave_art.gd`, `warden_laser.gd`, and `warden_sorcery.gd`).

*(Left untouched per strict v0.38.0 file ownership boundaries; safe to archive or delete in a cleanup PR.)*

---

## 5. Non-Shipping Tool / Doc References Flagged for Follow-Up

The following non-shipping scripts and documents outside v0.38.0 runtime ownership still reference the removed `game/assets/mark.svg` or previous `0.37.0` version string and should be updated by the release orchestrator when updating tooling/docs:
- `tools/balance/approach18.py` (line 252)
- `tools/balance/build.py` (lines 26, 34)
- `tools/review/offline.py` (line 71)
- `tools/review/m17_review.py` (line 466)
- `DESIGN.md` (line 104)
- `tools/playtest_service/rules.json` (line 1720 — `config/version="0.37.0"`)

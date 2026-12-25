#!/usr/bin/env python3
"""
Deterministic 10-Hour / 1,000m Story Mode numerical balance simulator for Abyssal Kitchen v0.32.0.

Models and verifies ALL v0.32.0 systems synced directly with GDScript sources:
1. 1,000m x 2,000m Continental World (401x400 tiles, 2.5m/tile horizontal, 5m/tile vertical)
   with 15 Underground Anchor Relays (3 per stratum across West / Center / East wings) and
   composite Per-Stratum Exploration % (game/core/strata.gd):
   - Fog-of-war coverage (55%) across x in [-192, +192] with central shaft (|x| <= 14)
     discounted to 0.35x weight and lateral wings at 1.0x weight
   - ALL Landmark / Ruin / Event / Harvest / Elite / Mid-Boss / Boss discoveries (25%)
   - Layer story quests (12%, 3 per stratum = 15 total)
   - Depth penetration within the stratum (8%)
   - Strict 100% gate: fog >= 98%, depth >= 99%, ALL landmarks, and ALL layer story quests
2. 15 Interlocking Main Story Quests (3 per stratum in catalog.gd & commissions.gd):
   - S1: story_s1_lightroot -> story_s1_survey (Bit Lv1-2) -> story_rope_lv2 (Rope Lv2)
   - S2: story_s2_sluice -> story_s2_caverns (Bit Lv3-4) -> story_rope_lv3 (Rope Lv3)
   - S3: story_s3_prism -> story_s3_moth -> story_rope_lv4 (Rope Lv4 + Bit Lv5-6, antitoxin)
   - S4: story_s4_magrail -> story_s4_arachnid -> story_s4_sanctum (Bit Lv7-8 + Rope Lv5)
   - S5: story_s5_altars -> story_s5_guardian (Boss) -> story_s5_banquet (Repaired 3/3)
3. Lv1-Lv5 Master Gear (catalog.gd, game.gd, outfit.gd, arsenal.gd):
   - rope_range [120, 220, 340, 520, 680] tiles (600m..3,400m)
   - HP [100, 135, 170, 210, 260], O2 [150, 220, 300, 400, 520]
   - Blade [15, 24, 34, 46, 62], Pulse [9, 15, 22, 30, 41], Drill [1.0..4.1], Pack [32..112kg]
   - Deep Pressure Shield Bit Lv1-Lv8 ([240..2300m])
4. Combat Matrix across Regular Mobs, 3 Elites, 4 Stratum Mid-Bosses (tortoise 210,
   jelly 320, chronomoth 440, arachnid 580 + 3x45 pylons), and 3-Phase Final Sanctum Boss
   (Ground Pillars -> Low-G Star-Mirror Reflectors -> Core-Flame Overdrive + O2 Bubbles).
5. 15 Stratum Dishes + bread with Dish Mastery Lv1-Lv5 (1.00x..1.90x) & 3 Special Diner Nights
   (critic_raid, caravan_feast, farewell_banquet) — verifies smooth tier scaling and ZERO
   infinite money exploits.
6. Zero early chip / relic progression leaks in S1-S2 verified against commissions.gd,
   districts.gd, crosscut.gd, sites.gd, bazaar.gd, depth_events.gd, and seams.gd.
7. Realistic 10-Hour Story Mode campaign pacing (~60-72 in-game days x ~9 min/day = 9.5-10.5 h).

Usage:
    python3 tools/balance/simulate_progression.py [--report docs/balance/v27_simulation_report.md]
"""

from __future__ import annotations

import argparse
import re
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Tuple


# ---------------------------------------------------------------------------
# Authoritative v0.32.0 constants mirrored from GDScript sources
# ---------------------------------------------------------------------------

REPO_ROOT = Path(__file__).resolve().parents[2]

WORLD_WIDTH_TILES = 401
WORLD_DEPTH_TILES = 400
HORIZONTAL_METERS_PER_TILE = 2.5
CONTINENT_METERS_PER_TILE = 5
WORLD_WIDTH_M = round((WORLD_WIDTH_TILES - 1) * HORIZONTAL_METERS_PER_TILE)  # 1,000 m
WORLD_DEPTH_M = WORLD_DEPTH_TILES * CONTINENT_METERS_PER_TILE                # 2,000 m

ACTIVE_HALF_SPAN = 192
SHAFT_HALF_SPAN = 14
SHAFT_FOG_WEIGHT = 0.35
FOG_WEIGHT = 55.0
LANDMARK_WEIGHT = 25.0
QUEST_WEIGHT = 12.0
DEPTH_WEIGHT = 8.0
SHAFT_EXCLUSION_X = {"crystal": 18, "chip": 26, "relic": 30}
FIRST_CRYSTAL_OUTCROP_M = (240, 290)  # Single lateral S1 outcrop at |x| in [26..44]

# 15 Anchor Relays mirrored from game/world/stratum_relays.gd SITES
ANCHOR_RELAYS = [
    {"id": "s1_w", "stratum": 1, "wing": "西翼", "x": -136, "y": 30},
    {"id": "s1_c", "stratum": 1, "wing": "中枢", "x": 0,    "y": 30},
    {"id": "s1_e", "stratum": 1, "wing": "东翼", "x": 136,  "y": 30},
    {"id": "s2_w", "stratum": 2, "wing": "西翼", "x": -140, "y": 100},
    {"id": "s2_c", "stratum": 2, "wing": "中枢", "x": 0,    "y": 100},
    {"id": "s2_e", "stratum": 2, "wing": "东翼", "x": 140,  "y": 100},
    {"id": "s3_w", "stratum": 3, "wing": "西翼", "x": -144, "y": 190},
    {"id": "s3_c", "stratum": 3, "wing": "中枢", "x": 0,    "y": 190},
    {"id": "s3_e", "stratum": 3, "wing": "东翼", "x": 144,  "y": 190},
    {"id": "s4_w", "stratum": 4, "wing": "西翼", "x": -144, "y": 280},
    {"id": "s4_c", "stratum": 4, "wing": "中枢", "x": 0,    "y": 280},
    {"id": "s4_e", "stratum": 4, "wing": "东翼", "x": 144,  "y": 280},
    {"id": "s5_w", "stratum": 5, "wing": "西翼", "x": -132, "y": 352},
    {"id": "s5_c", "stratum": 5, "wing": "中枢", "x": 0,    "y": 352},
    {"id": "s5_e", "stratum": 5, "wing": "东翼", "x": 132,  "y": 352},
]

STRATA = [
    {
        "id": 1,
        "name": "S1 表层荧苔层",
        "range_m": (0, 300),
        "mid_m": 160,
        "scale": 1.00,
        "target_pct": 35,
        "band_tiles": 3400,
        "landmarks_total": 6,
        "story_quests": ["story_s1_lightroot", "story_s1_survey", "story_rope_lv2"],
        "elite": None,
        "midboss": "tortoise",
        "mobs": ["crab", "bat", "slime"],
        "tier_armor": 1,
        "tier_ward": 0,
        "tier_weapon": 1,
        "tier_overdrive": 0,
        "tier_gems_mult": 1.00,
        "under_armor": 1,
    },
    {
        "id": 2,
        "name": "S2 暗河潮窟层",
        "range_m": (300, 700),
        "mid_m": 480,
        "scale": 1.55,
        "target_pct": 40,
        "band_tiles": 5000,
        "landmarks_total": 7,
        "story_quests": ["story_s2_sluice", "story_s2_caverns", "story_rope_lv3"],
        "elite": ("镜钳岩蟹", 320, 151, "crab", 1.31, 0.52),
        "midboss": "jelly",
        "mobs": ["crab", "mole", "slime", "golem"],
        "tier_armor": 2,
        "tier_ward": 1,
        "tier_weapon": 2,
        "tier_overdrive": 1,
        "tier_gems_mult": 1.18,
        "under_armor": 1,
    },
    {
        "id": 3,
        "name": "S3 毒沼晶窟层",
        "range_m": (700, 1200),
        "mid_m": 920,
        "scale": 2.35,
        "target_pct": 42,
        "band_tiles": 6000,
        "landmarks_total": 8,
        "story_quests": ["story_s3_prism", "story_s3_moth", "story_rope_lv4"],
        "elite": ("逐金鼹王", 760, 197, "mole", 1.36, 0.40),
        "midboss": "chronomoth",
        "mobs": ["mole", "slime", "golem"],
        "tier_armor": 3,
        "tier_ward": 2,
        "tier_weapon": 3,
        "tier_overdrive": 2,
        "tier_gems_mult": 1.38,
        "under_armor": 1,
    },
    {
        "id": 4,
        "name": "S4 熔脊古械层",
        "range_m": (1200, 1600),
        "mid_m": 1380,
        "scale": 3.35,
        "target_pct": 42,
        "band_tiles": 5000,
        "landmarks_total": 6,
        "story_quests": ["story_s4_magrail", "story_s4_arachnid", "story_s4_sanctum"],
        "elite": ("焚脉傀儡", 1240, 258, "golem", 1.43, 0.30),
        "midboss": "arachnid",
        "mobs": ["mole", "golem"],
        "tier_armor": 4,
        "tier_ward": 3,
        "tier_weapon": 4,
        "tier_overdrive": 3,
        "tier_gems_mult": 1.62,
        "under_armor": 2,
    },
    {
        "id": 5,
        "name": "S5 圣殿裂隙层",
        "range_m": (1600, 2000),
        "mid_m": 1880,
        "scale": 4.50,
        "target_pct": 30,
        "band_tiles": 3200,
        "landmarks_total": 1,
        "story_quests": ["story_s5_altars", "story_s5_guardian", "story_s5_banquet"],
        "elite": None,
        "midboss": None,
        "mobs": ["mole", "golem"],
        "tier_armor": 5,
        "tier_ward": 4,
        "tier_weapon": 5,
        "tier_overdrive": 4,
        "tier_gems_mult": 1.62,
        "under_armor": 2,
    },
]

STRATA_BY_ID = {s["id"]: s for s in STRATA}

# 4 Stratum Wing Mid-Bosses mirrored from game/world/stratum_midbosses.gd SPECS
MIDBOSS_SPECS = {
    "tortoise": {
        "name": "巨型苔背龟",
        "stratum": 1,
        "cell": (112, 42),
        "depth_m": 210,
        "horiz_m": 280,
        "hp": 210,
        "atk": 14,
        "armored_mult": 0.45,
        "weak_mult": 2.00,
        "setup_s": 3.2,
        "mech_label": "光根/钻击破苔甲 (0.45×→2.0×)",
        "drops": {"crystal": 3, "meat": 3},
    },
    "jelly": {
        "name": "月潮伞母",
        "stratum": 2,
        "cell": (-116, 114),
        "depth_m": 570,
        "horiz_m": 290,
        "hp": 320,
        "atk": 18,
        "armored_mult": 0.85,
        "weak_mult": 1.75,
        "regen_hps": 4.0,
        "setup_s": 2.6,
        "mech_label": "水闸/退潮失水虚弱 (0.85×→1.75×)",
        "drops": {"pearls": 1, "crystal": 4, "eel": 3},
    },
    "chronomoth": {
        "name": "双秒蝶后",
        "stratum": 3,
        "cell": (124, 204),
        "depth_m": 1020,
        "horiz_m": 310,
        "hp": 440,
        "atk": 23,
        "armored_mult": 0.65,
        "weak_mult": 1.85,
        "setup_s": 3.4,
        "mech_label": "棱镜共鸣/脉冲破镜像 (0.65×→1.85×)",
        "drops": {"chip": 2, "crystal": 4, "spice": 3},
    },
    "arachnid": {
        "name": "雷霆机枢蜘蛛",
        "stratum": 4,
        "cell": (128, 292),
        "depth_m": 1460,
        "horiz_m": 320,
        "hp": 580,
        "pylon_count": 3,
        "pylon_hp": 45,
        "atk": 28,
        "armored_mult": 0.45,
        "weak_mult": 1.80,
        "setup_s": 3.8,
        "mech_label": "过载/击毁3座雷枢破盾 (0.45×→1.80×)",
        "drops": {"chip": 3, "relic": 1, "carapace": 1},
    },
}

# Exact material depth floors in meters (mirrored in game/world/seams.gd STRATUM_DEPTH_FLOORS & DISTRICTS)
MATERIAL_DEPTH_FLOORS_M = {
    "stone": 20,
    "ore": 20,
    "cap": 20,
    "meat": 30,
    "spice": 120,
    "eel": 300,
    "crystal": 340,
    "chip": 800,
    "relic": 1200,
}

# Exact item depth horizons (min_row * 5, max_row * 5) mirrored from seams.gd DISTRICTS
MATERIAL_DEPTH_BANDS_M = {
    "stone": (20, 1100),
    "cap": (20, 400),
    "ore": (20, 1500),
    "spice": (120, 800),
    "eel": (300, 950),
    "crystal": (340, 1750),
    "chip": (800, 1925),
    "relic": (1200, 1960),
}

# Exact item weight (kg), volume (slots), sell price & reference value from catalog.gd ITEMS
ITEM_MASS_VOL = {
    "stone": (2.0, 1),
    "ore": (2.5, 2),
    "crystal": (1.0, 2),
    "cap": (0.5, 1),
    "meat": (1.0, 1),
    "spice": (0.25, 1),
    "eel": (1.5, 2),
    "relic": (3.0, 3),
    "chip": (0.5, 1),
    "pearls": (0.5, 1),
    "antitoxin": (0.5, 1),
    "cinder": (0.5, 1),
}

ITEM_SELL_PRICES = {
    "stone": 3,
    "ore": 7,
    "crystal": 14,
    "cap": 4,
    "meat": 6,
    "spice": 10,
    "eel": 12,
    "relic": 42,
    "chip": 28,
}

# Exact base stats from dive_fauna.gd STATS
MOB_BASE = {
    "crab": {"name": "岩蟹", "hp": 24, "atk": 10},
    "bat": {"name": "晶翼蝠", "hp": 18, "atk": 9},
    "slime": {"name": "沼团", "hp": 36, "atk": 13},
    "mole": {"name": "掘金鼹", "hp": 38, "atk": 12},
    "golem": {"name": "熔岩傀儡", "hp": 58, "atk": 16},
    "boss": {"name": "断层吞掘者", "hp": 410, "atk": 24},
}

# Exact Lv1-Lv5 equipment stats from catalog.gd / arsenal.gd / game.gd / outfit.gd
ARMOR_HP = [100, 135, 170, 210, 260]
OXYGEN_TANK = [150, 220, 300, 400, 520]
PACK_WEIGHT = [32.0, 48.0, 64.0, 86.0, 112.0]
PACK_VOLUME = [24, 36, 48, 60, 76]
DRILL_SPEED = [1.0, 1.5, 2.1, 3.0, 4.1]
WARD_DR = [0.0, 0.14, 0.20, 0.26, 0.32]
OVERDRIVE_CD = [0.0, 0.16, 0.20, 0.24, 0.28]
BLADE_DMG = [15, 24, 34, 46, 62]
BLADE_CD = 0.36
PULSE_DMG = [9, 15, 22, 30, 41]
PULSE_CD = 0.24

ROPE_RANGE_TILES = [120, 220, 340, 520, 680]  # game.gd rope_range(1..5)
ROPE_LIMIT_M = [t * CONTINENT_METERS_PER_TILE for t in ROPE_RANGE_TILES]  # [600, 1100, 1700, 2600, 3400]
BIT_LIMIT_M = [240, 420, 620, 840, 1100, 1380, 1680, 2020, 2300]          # outfit.gd LIMIT * 5m

GEAR_COSTS = {
    "rope": [
        {"credits": 55, "stone": 2, "ore": 1},
        {"credits": 115, "ore": 2, "crystal": 1},
        {"credits": 225, "chip": 1, "crystal": 3},
        {"credits": 420, "chip": 3, "relic": 1, "crystal": 4},
    ],
    "oxygen": [
        {"credits": 45, "stone": 1, "ore": 1},
        {"credits": 95, "ore": 2, "crystal": 1},
        {"credits": 165, "chip": 1, "ore": 3},
        {"credits": 360, "chip": 2, "relic": 1, "crystal": 3},
    ],
    "drill": [
        {"credits": 55, "ore": 2},
        {"credits": 105, "ore": 2, "crystal": 2},
        {"credits": 195, "chip": 1, "crystal": 3},
        {"credits": 395, "chip": 3, "relic": 1, "crystal": 4},
    ],
    "pack": [
        {"credits": 50, "stone": 2},
        {"credits": 110, "stone": 2, "ore": 2, "crystal": 1},
        {"credits": 170, "chip": 1, "ore": 2},
        {"credits": 350, "chip": 2, "relic": 1, "crystal": 3},
    ],
    "armor": [
        {"credits": 65, "stone": 1, "ore": 1},
        {"credits": 125, "stone": 2, "ore": 2, "crystal": 1},
        {"credits": 165, "chip": 1, "crystal": 2},
        {"credits": 370, "chip": 2, "relic": 1, "crystal": 4},
    ],
    "blade": [
        {"credits": 45, "ore": 1},
        {"credits": 90, "ore": 2, "crystal": 1},
        {"credits": 185, "chip": 1, "ore": 3},
        {"credits": 340, "chip": 2, "relic": 1, "crystal": 3},
    ],
    "pulse": [
        {"credits": 55, "ore": 1},
        {"credits": 115, "ore": 2, "crystal": 1},
        {"credits": 200, "chip": 1, "crystal": 2},
        {"credits": 380, "chip": 3, "relic": 1, "crystal": 3},
    ],
}

# bazaar.gd / surface_world.gd / depth_events.gd rules
SURFACE_RAW_PRICES = {
    "stone": 23,
    "ore": 45,
    "crystal": 83,
    "chip": 147,
    "cap": 18,
    "meat": 27,
    "spice": 36,
    "eel": 45,
}
SURFACE_QUOTAS = {
    "stone": 2,
    "ore": 1,
    "crystal": 1,
    "chip": 1,
    "cap": 2,
    "meat": 1,
    "spice": 1,
    "eel": 1,
}
SURFACE_CARAVAN_GOODS = {
    10: ["cap", "stone", "ore", "meat"],
    11: ["spice", "eel", "crystal", "chip"],
}
DEPTH_EVENT_PRIZES = {
    "rescue": ("cap", 2),
    "tune": ("crystal", 2),
    "fossil": ("crystal", 2),
    "pollinate": ("spice", 3),
    "forge": ("chip", 1),
    "jet": ("eel", 3),
    "cargo": ("relic", 1),
    "lens": ("chip", 2),
}

MODULE_COSTS = {
    "overdrive": [
        {"credits": 18, "cap": 1},
        {"credits": 45, "ore": 1},
        {"credits": 92, "ore": 2},
        {"credits": 162, "carapace": 1},
    ],
    "ward": [
        {"credits": 26, "ore": 1},
        {"credits": 45, "stone": 2},
        {"credits": 94, "ore": 3},
        {"credits": 155, "carapace": 1},
    ],
}

SHOP_COSTS = {
    "stove": [{"credits": 65, "stone": 2, "ore": 1}, {"credits": 170, "ore": 2, "crystal": 2}],
    "seats": [{"credits": 60, "stone": 2}, {"credits": 150, "stone": 2, "ore": 1}],
    "hangar": [{"credits": 75, "stone": 2, "ore": 2}, {"credits": 215, "ore": 3, "crystal": 2}],
    "cook": [{"credits": 95}, {"credits": 210, "crystal": 1}],
    "guard": [{"credits": 65}, {"credits": 145, "ore": 1}],
}

# Exact 8 ranks of Deep Pressure Shield from outfit.gd PRICES["bit"]
BIT_COSTS = [
    {"credits": 45, "stone": 1, "ore": 1},
    {"credits": 95, "ore": 2, "crystal": 1, "carapace": 1},
    {"credits": 165, "ore": 3, "crystal": 2},
    {"credits": 255, "ore": 3, "crystal": 3, "carapace": 1},
    {"credits": 350, "crystal": 3, "chip": 1, "antitoxin": 1},
    {"credits": 460, "ore": 4, "chip": 2, "carapace": 1},
    {"credits": 590, "ore": 5, "crystal": 4, "chip": 2},
    {"credits": 735, "ore": 6, "crystal": 5, "chip": 3},
]

PROTECTION_COSTS = {
    "mask": [
        {"credits": 75, "stone": 1, "ore": 2},
        {"credits": 120, "ore": 1, "crystal": 2},
        {"credits": 195, "crystal": 2, "chip": 1},
    ],
    "rod": [
        {"credits": 55, "ore": 2},
        {"credits": 115, "ore": 2, "crystal": 2},
        {"credits": 185, "ore": 3, "chip": 1},
    ],
    "shell": [
        {"credits": 65, "stone": 2, "ore": 1},
        {"credits": 115, "stone": 2, "crystal": 2},
        {"credits": 195, "ore": 2, "crystal": 1, "chip": 1},
    ],
}

# Exact 15 Main Story Quests mirrored from game/core/commissions.gd & catalog.gd
STORY_ORDER = [
    "story_s1_lightroot",
    "story_s1_survey",
    "story_rope_lv2",
    "story_s2_sluice",
    "story_s2_caverns",
    "story_rope_lv3",
    "story_s3_prism",
    "story_s3_moth",
    "story_rope_lv4",
    "story_s4_magrail",
    "story_s4_arachnid",
    "story_s4_sanctum",
    "story_s5_altars",
    "story_s5_guardian",
    "story_s5_banquet",
]

STORY_QUESTS = {
    "story_s1_lightroot": {
        "title": "表层光根图谱",
        "stratum": 1,
        "min_explore_pct": 20,
        "min_depth_m": 60,
        "cost": {"stone": 2, "cap": 1},
        "reward_credits": 45,
        "unlock_label": "表层光根图谱",
        "gear": "",
        "target_level": 0,
        "comic": "",
    },
    "story_s1_survey": {
        "title": "表层勘探图谱",
        "stratum": 1,
        "min_explore_pct": 35,
        "min_depth_m": 120,
        "cost": {"stone": 3, "ore": 2},
        "reward_credits": 65,
        "unlock_label": "深层抗压罩 1–2 级",
        "gear": "bit",
        "target_level": 1,
        "comic": "",
    },
    "story_rope_lv2": {
        "title": "老友的信号样本",
        "stratum": 1,
        "min_explore_pct": 45,
        "min_depth_m": 220,
        "cost": {"crystal": 1, "ore": 2},
        "reward_credits": 85,
        "unlock_label": "牵引绳 2 级",
        "gear": "rope",
        "target_level": 2,
        "comic": "ch2_rope_lv2",
    },
    "story_s2_sluice": {
        "title": "暗河水闸潮汐图",
        "stratum": 2,
        "min_explore_pct": 24,
        "min_depth_m": 360,
        "cost": {"ore": 3, "crystal": 1},
        "reward_credits": 95,
        "unlock_label": "暗河水闸潮汐图",
        "gear": "",
        "target_level": 0,
        "comic": "",
    },
    "story_s2_caverns": {
        "title": "暗河遗迹测绘",
        "stratum": 2,
        "min_explore_pct": 40,
        "min_depth_m": 460,
        "cost": {"ore": 3, "crystal": 2},
        "reward_credits": 120,
        "unlock_label": "深层抗压罩 3–4 级",
        "gear": "bit",
        "target_level": 3,
        "comic": "",
    },
    "story_rope_lv3": {
        "title": "中层中继校准",
        "stratum": 2,
        "min_explore_pct": 48,
        "min_depth_m": 560,
        "cost": {"pearls": 1, "crystal": 2},
        "reward_credits": 145,
        "unlock_label": "牵引绳 3 级",
        "gear": "rope",
        "target_level": 3,
        "comic": "",
    },
    "story_s3_prism": {
        "title": "晶棱声波共鸣谱",
        "stratum": 3,
        "min_explore_pct": 24,
        "min_depth_m": 780,
        "cost": {"crystal": 3, "spice": 2},
        "reward_credits": 165,
        "unlock_label": "晶棱声波共鸣谱",
        "gear": "",
        "target_level": 0,
        "comic": "",
    },
    "story_s3_moth": {
        "title": "毒沼深层配额",
        "stratum": 3,
        "min_explore_pct": 36,
        "min_depth_m": 880,
        "cost": {"crystal": 3, "chip": 1},
        "reward_credits": 195,
        "unlock_label": "毒沼深层配额",
        "gear": "",
        "target_level": 0,
        "comic": "",
    },
    "story_rope_lv4": {
        "title": "深渊核心信标",
        "stratum": 3,
        "min_explore_pct": 46,
        "min_depth_m": 960,
        "requires_discovery": "harvest/antitoxin",
        "cost": {"antitoxin": 1, "chip": 2},
        "reward_credits": 235,
        "unlock_label": "牵引绳 4 级 · 抗压罩 5–6 级",
        "gear": "rope",
        "target_level": 4,
        "comic": "",
    },
    "story_s4_magrail": {
        "title": "古械磁轨通行证",
        "stratum": 4,
        "min_explore_pct": 24,
        "min_depth_m": 1260,
        "cost": {"ore": 4, "chip": 1},
        "reward_credits": 260,
        "unlock_label": "古械磁轨通行证",
        "gear": "",
        "target_level": 0,
        "comic": "",
    },
    "story_s4_arachnid": {
        "title": "雷霆机枢校准码",
        "stratum": 4,
        "min_explore_pct": 36,
        "min_depth_m": 1380,
        "cost": {"crystal": 3, "chip": 2},
        "reward_credits": 295,
        "unlock_label": "雷霆机枢校准码",
        "gear": "",
        "target_level": 0,
        "comic": "",
    },
    "story_s4_sanctum": {
        "title": "古械圣殿密匙",
        "stratum": 4,
        "min_explore_pct": 46,
        "min_depth_m": 1480,
        "cost": {"chip": 2, "relic": 1},
        "reward_credits": 340,
        "unlock_label": "深层抗压罩 7–8 级 · 牵引绳 5 级",
        "gear": "bit",
        "target_level": 7,
        "comic": "ch5_sanctum_seals",
    },
    "story_s5_altars": {
        "title": "圣殿四象星锁共振",
        "stratum": 5,
        "min_explore_pct": 20,
        "min_depth_m": 1660,
        "cost": {"crystal": 3, "relic": 1},
        "reward_credits": 380,
        "unlock_label": "圣殿四象星锁共振",
        "gear": "",
        "target_level": 0,
        "comic": "ch3_ancient_gate",
    },
    "story_s5_guardian": {
        "title": "地心焰重燃核心",
        "stratum": 5,
        "min_explore_pct": 32,
        "min_depth_m": 1800,
        "requires_discovery": "boss",
        "cost": {"crystal": 2},
        "reward_credits": 450,
        "unlock_label": "地心焰重燃核心",
        "gear": "",
        "target_level": 0,
        "comic": "ch4_finale",
    },
    "story_s5_banquet": {
        "title": "星港告别盛宴",
        "stratum": 5,
        "min_explore_pct": 35,
        "min_depth_m": 1800,
        "requires_repaired": 3,
        "cost": {},
        "reward_credits": 520,
        "unlock_label": "星港告别盛宴",
        "gear": "",
        "target_level": 0,
        "comic": "ch6_farewell_banquet",
    },
}

# Exact 15 Stratum Dishes + bread mirrored from game/core/catalog.gd RECIPES
RECIPES = {
    "soup":              {"name": "灯菇汤",         "cost": {"cap": 1},                                    "price": 18,  "stove": 0, "stratum": 1},
    "grill":             {"name": "炙烤岩蟹",       "cost": {"meat": 1},                                   "price": 23,  "stove": 0, "stratum": 1},
    "moss_salad":        {"name": "荧苔脆沙拉",     "cost": {"cap": 2},                                    "price": 28,  "stove": 0, "stratum": 1},
    "spore_chowder":     {"name": "孢子奶油浓汤",   "cost": {"cap": 1, "meat": 1},                         "price": 34,  "stove": 0, "stratum": 1},
    "skewer":            {"name": "星椒蟹串",       "cost": {"meat": 1, "spice": 1},                       "price": 40,  "stove": 1, "stratum": 2},
    "rice":              {"name": "银鳗釜饭",       "cost": {"eel": 1, "cap": 1},                          "price": 48,  "stove": 1, "stratum": 2},
    "tide_sashimi":      {"name": "月潮银鳗刺身",   "cost": {"eel": 1, "spice": 1},                        "price": 56,  "stove": 1, "stratum": 2},
    "pearl_stew":        {"name": "月白蚌炖锅",     "cost": {"eel": 1, "cap": 2},                          "price": 64,  "stove": 1, "stratum": 2},
    "crystal_skewers":   {"name": "晶盐蜜烤串",     "cost": {"meat": 2, "spice": 1},                       "price": 72,  "stove": 1, "stratum": 3},
    "amber_broth":       {"name": "琥珀解毒清汤",   "cost": {"cap": 2, "spice": 1, "crystal": 1},          "price": 86,  "stove": 1, "stratum": 3},
    "feast":             {"name": "地心盛宴",       "cost": {"spice": 1, "eel": 1, "meat": 1},             "price": 80,  "stove": 2, "stratum": 4},
    "magma_steak":       {"name": "熔岩炙排",       "cost": {"meat": 2, "spice": 2},                       "price": 96,  "stove": 2, "stratum": 4},
    "volt_noodles":      {"name": "雷椒铁板面",     "cost": {"eel": 1, "meat": 1, "spice": 2},             "price": 108, "stove": 2, "stratum": 4},
    "starlight_souffle": {"name": "星隙舒芙蕾",     "cost": {"cap": 2, "spice": 2, "crystal": 1},          "price": 128, "stove": 2, "stratum": 5},
    "abyssal_banquet":   {"name": "深渊星海满汉全席","cost": {"meat": 2, "eel": 2, "spice": 2, "cap": 1},  "price": 165, "stove": 2, "stratum": 5},
    "bread":             {"name": "应急烤饼",       "cost": {},                                            "price": 4,   "stove": 0, "stratum": 0},
}

STRATUM_DISH_IDS = [k for k in RECIPES if k != "bread"]

MASTERY_THRESHOLDS = [0, 3, 8, 16, 28]
MASTERY_MULT = [1.00, 1.18, 1.38, 1.62, 1.90]
MASTERY_TIP_STEP = 0.04

SPECIAL_NIGHT_LABELS = {
    "critic_raid": "美食评审突访夜",
    "caravan_feast": "星际商队盛宴夜",
    "farewell_banquet": "星港告别盛宴",
}

REPAIRS = [
    {"name": "密封舱体", "cost": {"stone": 3, "ore": 2, "servo": 1, "carapace": 1}},
    {"name": "校准航电", "cost": {"ore": 2, "crystal": 1, "relic": 1, "gyro": 1, "carapace": 1}},
    {"name": "重燃引擎", "cost": {"ore": 1, "crystal": 2, "core": 1, "igniter": 1, "carapace": 1}},
]

# Combat & Boss Oxygen constants mirrored from dive_fauna.gd, gate_endurance.gd, boss_oxygen.gd & stratum_midbosses.gd
CONTINENTAL_MOB_HP_BASE = 1.85
BOSS_HP_STRATUM_MULT = 1.48
BOSS_ATK_SCALE_SLOPE = 0.45
GATE_ENDURANCE_BASE = 4200
BOSS_O2_BUBBLE_REFILL = 36.0
BOSS_O2_VENT_PERIOD = 20.0
BOSS_O2_DAMAGE_CHUNK_FRAC = 0.10
BOSS_O2_BURN_RATE = 3.20
SANCTUM_MIRROR_PCT = 0.055  # 5.5% boss max HP per Star-Mirror reflection (Phase 2)

# Realistic player combat uptime fractions (dodging, positioning, shields, mechanisms)
UPTIME_MOB = 0.48
UPTIME_ELITE = 0.45
UPTIME_MIDBOSS = 0.31
UPTIME_BOSS = 0.36

# Realistic 10-hour pacing targets (in-game days & minutes per day)
TARGET_DAYS_MIN = 60
TARGET_DAYS_MAX = 72
TARGET_HOURS_MIN = 9.5
TARGET_HOURS_MAX = 10.5


def stratum_scale(depth_m: float) -> float:
    if depth_m < 300.0:
        return 1.00
    if depth_m < 700.0:
        return 1.55
    if depth_m < 1200.0:
        return 2.35
    if depth_m < 1600.0:
        return 3.35
    return 4.50


def stratum_for_depth(depth_m: float) -> int:
    if depth_m < 300.0:
        return 1
    if depth_m < 700.0:
        return 2
    if depth_m < 1200.0:
        return 3
    if depth_m < 1600.0:
        return 4
    return 5


def surface_merchant_kind(day: int) -> int | None:
    """Calmer merchant cadence: Day 1/5/7/11...=supply(10), 3/6/9/12...=mystic(11), 2/4/8/10...=none."""
    rem = day % 6
    if rem in (1, 5):
        return 10
    if rem in (3, 0):
        return 11
    return None


def special_night_type(day: int, repaired: int, farewell_done: bool) -> str:
    """Exact mirror of game/food/shift.gd special_night_type(s)."""
    if repaired >= 3 and not farewell_done:
        return "farewell_banquet"
    if day >= 8 and day % 8 == 0:
        return "caravan_feast"
    if day >= 6 and day % 6 == 0:
        return "critic_raid"
    return ""


def shop_item_allowed(st: "CampaignState", item: str, on_surface: bool = True) -> bool:
    """Exact mirror of game/world/bazaar.gd material_unlocked(s, id)."""
    _ = on_surface
    if item == "relic":
        return False
    if item == "spice":
        return st.deepest_m >= 120 or ("story_s1_survey" in st.story_quests) or st.count("spice") > 0
    if item == "eel":
        return st.deepest_m >= 300 or ("story_s1_survey" in st.story_quests)
    if item == "crystal":
        return ("story_rope_lv2" in st.story_quests) or (st.stratum_pct(2) >= 30)
    if item == "chip":
        return ("story_rope_lv3" in st.story_quests) and (st.stratum_pct(3) >= 30 or st.deepest_m >= 800)
    return True


def compute_stratum_pct(
    stratum_id: int,
    fog_tiles: int,
    landmarks: int,
    deepest_m: int,
    shaft_tiles: int = 0,
    quests_done: int = 0,
) -> int:
    """Exact mirror of game/core/strata.gd strict 100% composite exploration formula."""
    layer = STRATA_BY_ID[stratum_id]
    min_m, max_m = layer["range_m"]
    eff_shaft = max(0, min(fog_tiles, shaft_tiles))
    lateral_tiles = max(0, fog_tiles - eff_shaft)
    weighted_fog = float(lateral_tiles) + float(eff_shaft) * SHAFT_FOG_WEIGHT
    fog_ratio = min(1.0, max(0.0, weighted_fog / float(layer["band_tiles"])))
    total_lm = int(layer["landmarks_total"])
    found_lm = max(0, min(total_lm, landmarks))
    total_q = len(layer["story_quests"])
    found_q = max(0, min(total_q, quests_done))
    lm_weight = LANDMARK_WEIGHT + (QUEST_WEIGHT if total_q == 0 else 0.0)
    q_weight = QUEST_WEIGHT if total_q > 0 else 0.0
    lm_bonus = (float(found_lm) / float(total_lm)) * lm_weight if total_lm > 0 else 0.0
    q_bonus = (float(found_q) / float(total_q)) * q_weight if total_q > 0 else 0.0
    depth_ratio = min(1.0, max(0.0, (deepest_m - min_m) / max(1.0, float(max_m - min_m))))
    all_lm_done = total_lm == 0 or found_lm >= total_lm
    all_q_done = total_q == 0 or found_q >= total_q
    raw = fog_ratio * FOG_WEIGHT + lm_bonus + q_bonus + depth_ratio * DEPTH_WEIGHT
    pct = max(0, min(100, round(raw)))
    if pct >= 100 and not (fog_ratio >= 0.98 and all_lm_done and all_q_done and depth_ratio >= 0.99):
        pct = 99
    return pct


def gate_endurance_pool(raw_hp: int) -> int:
    """Exact mirror of game/world/gate_endurance.gd pool(old)."""
    return GATE_ENDURANCE_BASE + max(0, min(2600, raw_hp - 410)) * 2


def dish_level(cooked: int) -> int:
    lv = 1
    for i, threshold in enumerate(MASTERY_THRESHOLDS):
        if cooked >= threshold:
            lv = i + 1
    return lv


def dish_sell_price(dish_id: str, cooked: int, is_special: bool = True, night_event: str = "") -> int:
    """Exact mirror of game/food/shift.gd _list_price(id, special, rare)."""
    base = float(RECIPES[dish_id]["price"])
    if dish_id != "bread":
        base *= MASTERY_MULT[dish_level(cooked) - 1]
    total = round(base)
    if night_event == "caravan_feast" and dish_id != "bread":
        total = round(total * 1.30)
    if is_special and dish_id != "bread":
        total = round(total * 1.25)
    return int(total)


def player_raw_dps(weapon_lv: int, overdrive_lv: int, gem_mult: float) -> float:
    """Average of primary weapons (blade & pulse) at Lv1-Lv5, module, and gem synergy."""
    cd_mult = 1.0 - OVERDRIVE_CD[overdrive_lv]
    blade_dps = (BLADE_DMG[weapon_lv - 1] / (BLADE_CD * cd_mult)) * gem_mult
    pulse_dps = (PULSE_DMG[weapon_lv - 1] / (PULSE_CD * cd_mult)) * gem_mult
    return 0.5 * (blade_dps + pulse_dps)


def player_ehp(armor_lv: int, ward_lv: int) -> float:
    hp = ARMOR_HP[armor_lv - 1]
    dr = WARD_DR[ward_lv]
    return hp / (1.0 - dr)


def day_playtime_minutes(stratum_id: int, night_event: str, milestone_count: int) -> float:
    """
    Realistic real-world minutes per in-game day across the 1,000m world:
    - Camp prep / NPCs / workshop / quests: 1.35 - 1.85 min
    - Underground expedition across lateral wings & relays: 4.35 - 5.65 min (scales with depth)
    - Night diner service + debrief: 2.00 - 2.45 min (+0.40 min on special diner nights)
    Averages ~9.0 min/day across a 64-68 day campaign (~9.7-10.2 hours total).
    """
    camp_min = 1.25 + 0.10 * stratum_id + min(0.25, 0.06 * milestone_count)
    dive_min = 4.10 + 0.30 * stratum_id
    diner_min = 1.95 + 0.08 * stratum_id + (0.40 if night_event else 0.0)
    return round(camp_min + dive_min + diner_min, 2)


# ---------------------------------------------------------------------------
# Combat Matrix: Regular Mobs, Elites, 4 Mid-Bosses & 3-Phase Sanctum Boss
# ---------------------------------------------------------------------------

def evaluate_combat_matrix() -> Tuple[List[dict], List[dict], List[dict], dict, List[str]]:
    """Compute TTK, HTD across S1-S5 mobs, 3 elites, 4 mid-bosses, and 3-phase Sanctum Boss."""
    stratum_rows = []
    elite_rows = []
    midboss_rows = []
    failures = []

    for st in STRATA:
        scale = st["scale"]
        dps_raw = player_raw_dps(st["tier_weapon"], st["tier_overdrive"], st["tier_gems_mult"])
        dps_mob = dps_raw * UPTIME_MOB
        ehp_ok = player_ehp(st["tier_armor"], st["tier_ward"])
        ehp_under = player_ehp(st["under_armor"], 0)

        rep_mob = st["mobs"][-1]
        mob_hp = round(MOB_BASE[rep_mob]["hp"] * CONTINENTAL_MOB_HP_BASE * scale)
        mob_atk = round(MOB_BASE[rep_mob]["atk"] * scale)
        avg_hp = sum(round(MOB_BASE[k]["hp"] * CONTINENTAL_MOB_HP_BASE * scale) for k in st["mobs"]) / len(st["mobs"])
        avg_ttk = avg_hp / dps_mob
        rep_ttk = mob_hp / dps_mob
        htd_ok = ehp_ok / mob_atk
        htd_under = ehp_under / mob_atk

        ttk_pass = 2.5 <= rep_ttk <= 6.5
        htd_ok_pass = htd_ok >= 4.0
        htd_under_checked = st["id"] >= 3
        htd_under_pass = (not htd_under_checked) or (htd_under < 3.0)

        if not ttk_pass:
            failures.append(f"{st['name']} rep mob TTK {rep_ttk:.2f}s out of [2.5, 6.5]s")
        if not htd_ok_pass:
            failures.append(f"{st['name']} tier-appropriate HTD {htd_ok:.2f} < 4.0")
        if not htd_under_pass:
            failures.append(f"{st['name']} under-geared HTD {htd_under:.2f} >= 3.0")

        stratum_rows.append({
            "stratum": st["name"],
            "range_m": f"{st['range_m'][0]}-{st['range_m'][1]}m",
            "scale": scale,
            "target_pct": st["target_pct"],
            "gear_tier": f"Lv{st['tier_armor']}/Lv{st['tier_weapon']}",
            "rep_mob": MOB_BASE[rep_mob]["name"],
            "mob_hp": mob_hp,
            "mob_atk": mob_atk,
            "player_raw_dps": round(dps_raw, 1),
            "rep_ttk_s": round(rep_ttk, 2),
            "avg_ttk_s": round(avg_ttk, 2),
            "tier_ehp": round(ehp_ok, 1),
            "htd_tier": round(htd_ok, 2),
            "under_ehp": round(ehp_under, 1),
            "htd_under": round(htd_under, 2),
            "ok": ttk_pass and htd_ok_pass and htd_under_pass,
        })

        # Elites
        if st["elite"] is not None:
            e_name, e_depth, e_base_hp, e_kind, e_dmg_mult, e_armor = st["elite"]
            strain = min(1.0, (e_depth / 5.0) / 100.0)
            e_hp = round(e_base_hp * (1.0 + strain * 0.39))
            eff_hp = e_hp / e_armor
            e_atk = round(MOB_BASE[e_kind]["atk"] * scale * e_dmg_mult)
            e_ehp = player_ehp(st["tier_armor"], min(4, st["tier_ward"] + (1 if st["id"] == 4 else 0)))
            dps_elite = dps_raw * UPTIME_ELITE
            e_ttk = eff_hp / dps_elite
            e_htd = e_ehp / e_atk
            e_htd_under = ehp_under / e_atk
            e_pass = (8.0 <= e_ttk <= 16.0) and (e_htd >= 4.0)
            if not e_pass:
                failures.append(f"Elite {e_name} TTK={e_ttk:.2f}s / HTD={e_htd:.2f} failed target")
            elite_rows.append({
                "name": e_name,
                "depth_m": e_depth,
                "stratum": st["name"],
                "raw_hp": e_hp,
                "eff_hp": round(eff_hp),
                "atk": e_atk,
                "ttk_s": round(e_ttk, 2),
                "htd_tier": round(e_htd, 2),
                "htd_under": round(e_htd_under, 2),
                "ok": e_pass,
            })

        # 4 Stratum Wing Mid-Bosses (tortoise, jelly, chronomoth, arachnid)
        mb_id = st.get("midboss")
        if mb_id is not None:
            mb = MIDBOSS_SPECS[mb_id]
            mb_hp = int(mb["hp"])
            mb_atk = int(mb["atk"])
            dps_mb = dps_raw * UPTIME_MIDBOSS
            # Mechanism-driven fight TTK vs brute-force TTK
            if mb_id == "tortoise":
                # 4 hits / light-root breaks moss shell (0.45x -> 2.0x weakpoint)
                crack_dmg = min(mb_hp * 0.15, dps_mb * mb["setup_s"] * mb["armored_mult"])
                rem_hp = max(0.0, mb_hp - crack_dmg)
                mech_ttk = mb["setup_s"] + rem_hp / (dps_mb * mb["weak_mult"])
                brute_ttk = mb_hp / (dps_mb * mb["armored_mult"])
            elif mb_id == "jelly":
                # Sluice drain / low tide gives 1.75x window; flooded gives 0.85x + 4 HP/s regen
                eff_mult = 0.35 * mb["armored_mult"] + 0.65 * mb["weak_mult"]
                mech_ttk = mb["setup_s"] + mb_hp / max(5.0, dps_mb * eff_mult - 1.4)
                brute_ttk = mb_hp / max(5.0, dps_mb * mb["armored_mult"] - mb["regen_hps"])
            elif mb_id == "chronomoth":
                # Pulse/prism shatters clones (0.65x -> 1.85x stagger window)
                pre_dmg = min(mb_hp * 0.25, dps_mb * mb["setup_s"] * 0.72)
                rem_hp = max(0.0, mb_hp - pre_dmg)
                mech_ttk = mb["setup_s"] + rem_hp / (dps_mb * mb["weak_mult"]) + 1.8
                brute_ttk = mb_hp / (dps_mb * mb["armored_mult"])
            else:  # arachnid: 3 Tesla Pylons (3 x 45 = 135 HP) shield body at 0.45x -> 1.80x collapse
                pylon_pool = mb["pylon_count"] * mb["pylon_hp"]
                pylon_time = mb["setup_s"] + pylon_pool / max(10.0, dps_mb * 0.90)
                bleed_dmg = min(mb_hp * 0.32, pylon_pool * 0.75)
                rem_hp = max(0.0, mb_hp - bleed_dmg)
                mech_ttk = pylon_time + rem_hp / (dps_mb * mb["weak_mult"])
                brute_ttk = mb_hp / (dps_mb * mb["armored_mult"])

            mb_htd_tier = ehp_ok / mb_atk
            mb_htd_under = ehp_under / mb_atk
            mb_ttk_ok = 7.0 <= mech_ttk <= 18.0
            mb_mech_reward_ok = brute_ttk > mech_ttk * 1.25
            mb_htd_ok = mb_htd_tier >= 4.0
            mb_pass = mb_ttk_ok and mb_mech_reward_ok and mb_htd_ok
            if not mb_pass:
                failures.append(
                    f"Mid-Boss {mb['name']} failed: mech_TTK={mech_ttk:.2f}s brute_TTK={brute_ttk:.2f}s HTD={mb_htd_tier:.2f}"
                )
            midboss_rows.append({
                "id": mb_id,
                "name": mb["name"],
                "stratum": st["name"],
                "depth_m": mb["depth_m"],
                "horiz_m": mb["horiz_m"],
                "hp": mb_hp,
                "pylon_hp": mb.get("pylon_count", 0) * mb.get("pylon_hp", 0),
                "atk": mb_atk,
                "mech_label": mb["mech_label"],
                "mech_ttk_s": round(mech_ttk, 2),
                "brute_ttk_s": round(brute_ttk, 2),
                "htd_tier": round(mb_htd_tier, 2),
                "htd_under": round(mb_htd_under, 2),
                "ok": mb_pass,
            })

    # 3-Phase Final Sanctum Boss via gate_endurance.gd pool(old) -> 4,670 (S1) to 8,842 HP (S5 Sanctum)
    s5 = STRATA[-1]
    boss_scale = s5["scale"]
    boss_raw_s1 = 645
    boss_hp_min = gate_endurance_pool(boss_raw_s1)  # 4,670 HP
    boss_raw_s5 = round(MOB_BASE["boss"]["hp"] * boss_scale * BOSS_HP_STRATUM_MULT)  # 2,731
    boss_pool_s5 = gate_endurance_pool(boss_raw_s5)  # 8,842 HP
    boss_atk = round(MOB_BASE["boss"]["atk"] * (1.0 + BOSS_ATK_SCALE_SLOPE * (boss_scale - 1.0)))

    # Evaluate BOTH Lv4 Gear (minimum endgame readiness) and Lv5 Master Gear (full 10-hour mastery)
    dps_lv4_raw = player_raw_dps(4, 4, 1.88)
    dps_lv5_raw = player_raw_dps(5, 4, s5["tier_gems_mult"])

    def _three_phase_boss_ttk(raw_dps: float) -> Tuple[float, float, float, float]:
        # Phase 1 (>65% HP): 35% pool, Ground Pillars + O2 bubbles, uptime 0.36
        p1_hp = boss_pool_s5 * 0.35
        t1 = p1_hp / (raw_dps * 0.36)
        # Phase 2 (30%-65% HP): 35% pool, Low-G + 2 Star-Mirror reflections (each 5.5% max HP)
        p2_hp = boss_pool_s5 * 0.35
        mirror_dmg = 2 * round(boss_pool_s5 * SANCTUM_MIRROR_PCT)
        t2 = max(4.0, (p2_hp - mirror_dmg) / (raw_dps * 0.32)) + 2.2
        # Phase 3 (0%-30% HP): 30% pool, Core-Flame Overdrive (faster boss cadence, burst O2 vents)
        p3_hp = boss_pool_s5 * 0.30
        t3 = p3_hp / (raw_dps * 0.33)
        return round(t1 + t2 + t3, 2), round(t1, 1), round(t2, 1), round(t3, 1)

    boss_ttk_lv4, _, _, _ = _three_phase_boss_ttk(dps_lv4_raw)
    boss_ttk_lv5, p1_s, p2_s, p3_s = _three_phase_boss_ttk(dps_lv5_raw)

    boss_ehp_lv4 = player_ehp(4, 4)
    boss_ehp_lv5 = player_ehp(5, 4)
    boss_ehp_under = player_ehp(s5["under_armor"], 0)
    boss_htd_lv4 = boss_ehp_lv4 / boss_atk
    boss_htd_lv5 = boss_ehp_lv5 / boss_atk
    boss_htd_under = boss_ehp_under / boss_atk

    # Boss Arena Oxygen Budget (Lv5 Master O2 = 520 + 35 = 555s; Lv4 O2 = 400 + 35 = 435s)
    # Arrives at 1880m via S5 Relay re-anchor or surface descent (~40% remaining tank)
    o2_entry_lv5 = (OXYGEN_TANK[4] + 35.0) * 0.40
    o2_burned_lv5 = boss_ttk_lv5 * BOSS_O2_BURN_RATE
    dmg_bubbles = int(1.0 / BOSS_O2_DAMAGE_CHUNK_FRAC) - 1  # 9 chunks
    vent_bubbles = int(boss_ttk_lv5 // BOSS_O2_VENT_PERIOD) * 2 + 2  # +2 Phase 3 burst bubbles
    bubbles_collected = round(dmg_bubbles * 0.45) + min(3, vent_bubbles // 3)
    o2_recovered = bubbles_collected * BOSS_O2_BUBBLE_REFILL
    o2_margin_no_bubbles = o2_entry_lv5 - o2_burned_lv5
    o2_margin_with_bubbles = o2_entry_lv5 + o2_recovered - o2_burned_lv5

    boss_hp_ok = (4600 <= boss_hp_min <= 4800) and (8700 <= boss_pool_s5 <= 9000)
    boss_ttk_ok = (50.0 <= boss_ttk_lv5 <= 85.0) and (55.0 <= boss_ttk_lv4 <= 85.0)
    boss_htd_ok = (boss_htd_lv5 >= 5.0) and (boss_htd_lv4 >= 4.0) and (boss_htd_under < 3.0)
    boss_o2_ok = o2_margin_with_bubbles > 60.0
    boss_pass = boss_hp_ok and boss_ttk_ok and boss_htd_ok and boss_o2_ok
    if not boss_pass:
        failures.append(
            f"3-Phase Sanctum Boss check failed: HP_min={boss_hp_min}, HP_S5={boss_pool_s5}, "
            f"TTK_Lv5={boss_ttk_lv5}s / TTK_Lv4={boss_ttk_lv4}s, HTD={boss_htd_lv5:.2f}/{boss_htd_lv4:.2f}/{boss_htd_under:.2f}, "
            f"O2_margin={o2_margin_with_bubbles:+.1f}s"
        )

    boss_summary = {
        "name": MOB_BASE["boss"]["name"],
        "depth_m": 1880,
        "hp_min": boss_hp_min,
        "raw_hp": boss_raw_s5,
        "pool_hp": boss_pool_s5,
        "atk": boss_atk,
        "ttk_s": boss_ttk_lv5,
        "ttk_lv4_s": boss_ttk_lv4,
        "phase_splits_s": (p1_s, p2_s, p3_s),
        "htd_tier": round(boss_htd_lv5, 2),
        "htd_lv4": round(boss_htd_lv4, 2),
        "htd_under": round(boss_htd_under, 2),
        "o2_entry_s": round(o2_entry_lv5, 1),
        "o2_burned_s": round(o2_burned_lv5, 1),
        "o2_recovered_s": round(o2_recovered, 1),
        "o2_margin_no_bubbles_s": round(o2_margin_no_bubbles, 1),
        "o2_margin_s": round(o2_margin_with_bubbles, 1),
        "ok": boss_pass,
    }
    return stratum_rows, elite_rows, midboss_rows, boss_summary, failures


# ---------------------------------------------------------------------------
# 15-Dish Economy & Anti-Exploit Evaluator
# ---------------------------------------------------------------------------

def evaluate_dish_economy() -> Tuple[List[dict], List[str]]:
    """Verify all 15 Stratum Dishes + Mastery Lv1-Lv5 scale monotonically with ZERO infinite money exploits."""
    rows = []
    failures = []
    by_stratum: Dict[int, List[int]] = {i: [] for i in range(1, 6)}

    for did in STRATUM_DISH_IDS:
        spec = RECIPES[did]
        base_p = int(spec["price"])
        lv5_p = dish_sell_price(did, 28, is_special=False)
        lv5_spec_p = dish_sell_price(did, 28, is_special=True)
        buy_cost = sum(SURFACE_RAW_PRICES[k] * v for k, v in spec["cost"].items())
        # Check max daily surface-bought craftable servings (respecting disjoint caravans & quotas)
        supply_set = set(SURFACE_CARAVAN_GOODS[10])
        mystic_set = set(SURFACE_CARAVAN_GOODS[11])
        uses_supply = any(k in supply_set for k in spec["cost"])
        uses_mystic = any(k in mystic_set for k in spec["cost"])
        same_day_buyable = not (uses_supply and uses_mystic)
        if same_day_buyable:
            max_daily_bought = min(SURFACE_QUOTAS.get(k, 0) // v for k, v in spec["cost"].items())
        else:
            max_daily_bought = 0

        lv1_no_arb = base_p <= buy_cost
        lv5_mult_ok = lv5_p == round(base_p * MASTERY_MULT[-1])
        quota_bounded = max_daily_bought <= 2
        ok = lv1_no_arb and lv5_mult_ok and quota_bounded
        if not ok:
            failures.append(
                f"Dish {did} failed economic invariant: base={base_p}, buy_cost={buy_cost}, "
                f"lv5={lv5_p}, max_daily_bought={max_daily_bought}"
            )
        by_stratum[spec["stratum"]].append(base_p)
        rows.append({
            "id": did,
            "name": spec["name"],
            "stratum": spec["stratum"],
            "stove": spec["stove"],
            "cost_str": " + ".join(f"{k}×{v}" for k, v in spec["cost"].items()),
            "base_price": base_p,
            "lv5_price": lv5_p,
            "lv5_special_price": lv5_spec_p,
            "surface_buy_cost": buy_cost,
            "lv1_margin": base_p - buy_cost,
            "max_daily_bought": max_daily_bought,
            "ok": ok,
        })

    # Verify strictly increasing average base price across strata S1 -> S5
    avgs = [sum(by_stratum[s]) / max(1, len(by_stratum[s])) for s in range(1, 6)]
    if not all(avgs[i] < avgs[i + 1] for i in range(4)):
        failures.append(f"Stratum average dish prices not strictly increasing S1->S5: {avgs}")

    # Verify raw item resale price < 40% of surface buy price (zero buy-resell loop)
    for item_id, buy_p in SURFACE_RAW_PRICES.items():
        sell_p = ITEM_SELL_PRICES[item_id]
        if sell_p >= buy_p * 0.40:
            failures.append(f"Raw item {item_id} resale {sell_p} >= 40% of surface buy {buy_p}")

    return rows, failures


# ---------------------------------------------------------------------------
# Direct GDScript Source Audit for Zero Early chip / relic Leaks (S1-S2)
# ---------------------------------------------------------------------------

def audit_early_progression_leaks() -> Tuple[bool, str]:
    """Inspect live GDScript files (commissions, districts, crosscut, sites, bazaar) for S1-S2 chip/relic leaks."""
    issues = []

    # 1. commissions.gd: S1-S2 REPORTS & TASTING_SUPPLIES must have zero chip/relic
    comm_text = (REPO_ROOT / "game/core/commissions.gd").read_text(encoding="utf-8")
    early_report_keys = {
        "event/rescue", "event/tune", "event/fossil", "event/pollinate",
        "elite/26", "midboss/tortoise", "midboss/jelly", "harvest/pearls",
        "hunt/ram", "dish/dawn", "dish/shell",
    }
    for key in early_report_keys:
        m = re.search(rf'\["{re.escape(key)}"[^\n]*\{{([^}}]+)\}}', comm_text)
        if not m:
            issues.append(f"commissions.gd missing {key}")
            continue
        bundle = m.group(1)
        if '"chip"' in bundle or '"relic"' in bundle:
            issues.append(f"commissions.gd early report {key} leaks chip/relic: {bundle}")
    m_shell = re.search(r'"dish/shell":\{([^}]+)\}', comm_text)
    if not m_shell or '"chip"' in m_shell.group(1) or '"relic"' in m_shell.group(1):
        issues.append("commissions.gd TASTING_SUPPLIES dish/shell leaks chip/relic")

    # 2. districts.gd: supper_preview Tier 2 awards crystal (not chip); Tier 3 gates chip behind deepest >= 140
    dist_text = (REPO_ROOT / "game/core/districts.gd").read_text(encoding="utf-8")
    if 'scan.tier>=2:rewards["crystal"]=2' not in dist_text:
        issues.append("districts.gd Tier 2 reward no longer crystal=2")
    if 'deepest",0))>=140:rewards["chip"]=1' not in dist_text:
        issues.append("districts.gd Tier 3 chip reward not gated by deepest >= 140 (700m)")

    # 3. crosscut.gd: yield_for(band) returns zero chip/relic for band < 7 (< 700m)
    cross_text = (REPO_ROOT / "game/core/crosscut.gd").read_text(encoding="utf-8")
    if 'if band<7:return {"crystal":2' not in cross_text:
        issues.append("crosscut.gd yield_for(band) missing band < 7 chip gate")

    # 4. sites.gd: S1-S2 ruin pots/crates/chests contain zero chip/relic
    sites_text = (REPO_ROOT / "game/field/sites.gd").read_text(encoding="utf-8")
    if 'if sid==1:cargo=["stone","ore","stone","ore"]' not in sites_text:
        issues.append("sites.gd S1 crate table mismatch")
    if 'elif sid==2:cargo=["ore","crystal","spice","ore"]' not in sites_text:
        issues.append("sites.gd S2 crate table mismatch")
    if 'elif sid==2:\n\t\t\tcargo="crystal"' not in sites_text:
        issues.append("sites.gd S2 chest table mismatch")

    # 5. bazaar.gd: relic permanently blocked, chip gated behind story_rope_lv3 + S3 >= 30% or deepest >= 800m
    baz_text = (REPO_ROOT / "game/world/bazaar.gd").read_text(encoding="utf-8")
    if '"relic":\n\t\t\treturn false' not in baz_text:
        issues.append("bazaar.gd does not permanently forbid relic sale")
    if 'story_rope_lv3") and (Strata.stratum_pct(s,3)>=30 or deepest_m>=800)' not in baz_text:
        issues.append("bazaar.gd chip gate mismatch")

    if issues:
        return False, "; ".join(issues)
    return True, "commissions.gd / districts.gd / crosscut.gd / sites.gd / bazaar.gd 全量核验：S1–S2 零 chip / relic 提前泄漏"


# ---------------------------------------------------------------------------
# 10-Hour Story Campaign Economic, Relay & Per-Stratum Exploration Simulator
# ---------------------------------------------------------------------------

@dataclass
class CampaignState:
    day: int = 1
    credits: int = 35
    rep: int = 10
    clues: int = 0
    repaired: int = 0
    fuel: int = 0
    boss_dead: bool = False
    farewell_banquet_done: bool = False
    deepest_m: int = 0
    clear_day: int = 0
    total_playtime_min: float = 0.0
    stratum_fog: Dict[int, int] = field(default_factory=lambda: {1: 0, 2: 0, 3: 0, 4: 0, 5: 0})
    stratum_shaft_fog: Dict[int, int] = field(default_factory=lambda: {1: 0, 2: 0, 3: 0, 4: 0, 5: 0})
    stratum_landmarks: Dict[int, int] = field(default_factory=lambda: {1: 0, 2: 0, 3: 0, 4: 0, 5: 0})
    stratum_entered_day: Dict[int, int] = field(default_factory=lambda: {1: 1})
    stratum_exit_pct: Dict[int, int] = field(default_factory=dict)
    relays_unlocked: List[str] = field(default_factory=list)
    midbosses_defeated: Dict[str, int] = field(default_factory=dict)
    gear: Dict[str, int] = field(default_factory=lambda: {k: 1 for k in GEAR_COSTS})
    modules: Dict[str, int] = field(default_factory=lambda: {"overdrive": 0, "ward": 0})
    shop: Dict[str, int] = field(default_factory=lambda: {k: 0 for k in SHOP_COSTS})
    prot: Dict[str, int] = field(default_factory=lambda: {"mask": 0, "rod": 0, "shell": 0})
    bit: int = 0
    gems_owned: int = 0
    stock: Dict[str, int] = field(default_factory=lambda: {"cap": 2, "stone": 1})
    discoveries: List[str] = field(default_factory=list)
    story_quests: Dict[str, int] = field(default_factory=dict)
    dish_cooked: Dict[str, int] = field(default_factory=dict)
    special_nights_seen: Dict[str, int] = field(default_factory=dict)
    comics_seen: List[str] = field(default_factory=lambda: ["ch1_call"])
    total_income: int = 0
    total_spent: int = 0

    def stratum_pct(self, sid: int) -> int:
        q_done = sum(1 for qid in STRATA_BY_ID[sid]["story_quests"] if qid in self.story_quests)
        return compute_stratum_pct(
            sid,
            self.stratum_fog[sid],
            self.stratum_landmarks[sid],
            self.deepest_m,
            shaft_tiles=self.stratum_shaft_fog[sid],
            quests_done=q_done,
        )

    def overall_explore_pct(self) -> int:
        return round(sum(self.stratum_pct(i) for i in range(1, 6)) / 5.0)

    def count(self, item: str) -> int:
        if item == "credits":
            return self.credits
        return self.stock.get(item, 0)

    def give(self, item: str, qty: int) -> None:
        if item == "credits":
            if qty > 0:
                self.total_income += qty
            self.credits = max(0, self.credits + qty)
        else:
            self.stock[item] = max(0, self.stock.get(item, 0) + qty)

    def has(self, cost: Dict[str, int]) -> bool:
        return all(self.count(k) >= v for k, v in cost.items())

    def pay(self, cost: Dict[str, int]) -> bool:
        if not self.has(cost):
            return False
        for k, v in cost.items():
            if k == "credits":
                self.total_spent += v
            self.give(k, -v)
        return True

    def max_reachable_depth_m(self) -> int:
        return min(ROPE_LIMIT_M[self.gear["rope"] - 1], BIT_LIMIT_M[self.bit])

    def rope_lock_reason(self) -> str:
        lv = self.gear["rope"]
        if lv == 1 and "story_rope_lv2" not in self.story_quests:
            return "locked:story_rope_lv2"
        if lv == 2 and "story_rope_lv3" not in self.story_quests:
            return "locked:story_rope_lv3"
        if lv == 3 and "story_rope_lv4" not in self.story_quests:
            return "locked:story_rope_lv4"
        if lv == 4 and "story_s4_sanctum" not in self.story_quests:
            return "locked:story_s4_sanctum"
        return ""

    def bit_lock_reason(self) -> str:
        if self.bit == 0 and "story_s1_survey" not in self.story_quests:
            return "locked:story_s1_survey"
        if self.bit == 2 and "story_s2_caverns" not in self.story_quests:
            return "locked:story_s2_caverns"
        if self.bit == 4 and "story_rope_lv4" not in self.story_quests:
            return "locked:story_rope_lv4"
        if self.bit == 6 and "story_s4_sanctum" not in self.story_quests:
            return "locked:story_s4_sanctum"
        return ""

    def try_deliver_story_quests(self, events: List[str]) -> None:
        for idx, qid in enumerate(STORY_ORDER):
            if qid in self.story_quests:
                continue
            if idx > 0 and STORY_ORDER[idx - 1] not in self.story_quests:
                continue
            spec = STORY_QUESTS[qid]
            if self.deepest_m < spec["min_depth_m"]:
                continue
            sid = spec["stratum"]
            cur_pct = self.stratum_pct(sid)
            if cur_pct < spec["min_explore_pct"]:
                continue
            req_disc = spec.get("requires_discovery", "")
            if req_disc:
                disc_ok = self.boss_dead if req_disc == "boss" else (req_disc in self.discoveries)
                if not disc_ok:
                    continue
            req_rep = int(spec.get("requires_repaired", 0))
            if req_rep > 0 and self.repaired < req_rep:
                continue
            if self.pay(spec["cost"]):
                self.story_quests[qid] = self.day
                self.give("credits", spec["reward_credits"])
                events.append(f"主线[{spec['title']}](S{sid} {cur_pct}%, +{spec['reward_credits']}cr)")
                comic = spec.get("comic", "")
                if comic and comic not in self.comics_seen:
                    self.comics_seen.append(comic)
                    events.append(f"漫画[{comic}]")

    def try_upgrade_gear(self, gid: str, events: List[str]) -> bool:
        lv = self.gear[gid]
        if lv >= 5:
            return False
        if gid == "rope" and self.rope_lock_reason():
            return False
        cost = GEAR_COSTS[gid][lv - 1]
        if self.pay(cost):
            self.gear[gid] += 1
            events.append(f"升级{gid}->Lv{self.gear[gid]}")
            return True
        return False

    def try_upgrade_module(self, mid: str, events: List[str]) -> bool:
        lv = self.modules[mid]
        if lv >= 4:
            return False
        cost = MODULE_COSTS[mid][lv]
        if self.pay(cost):
            self.modules[mid] += 1
            events.append(f"模组{mid}->Lv{self.modules[mid]}")
            return True
        return False

    def try_upgrade_prot(self, pid: str, events: List[str]) -> bool:
        lv = self.prot[pid]
        if lv >= len(PROTECTION_COSTS[pid]):
            return False
        cost = PROTECTION_COSTS[pid][lv]
        if self.pay(cost):
            self.prot[pid] += 1
            events.append(f"防护{pid}->Lv{self.prot[pid]}")
            return True
        return False

    def try_upgrade_shop(self, sid: str, events: List[str]) -> bool:
        lv = self.shop[sid]
        if lv >= 2:
            return False
        cost = SHOP_COSTS[sid][lv]
        if self.pay(cost):
            self.shop[sid] += 1
            events.append(f"餐厅{sid}->Lv{self.shop[sid]}")
            return True
        return False

    def try_upgrade_bit(self, events: List[str]) -> bool:
        if self.bit >= len(BIT_COSTS):
            return False
        if self.bit_lock_reason():
            return False
        cost = BIT_COSTS[self.bit]
        if self.pay(cost):
            self.bit += 1
            events.append(f"抗压罩->Lv{self.bit}({BIT_LIMIT_M[self.bit]}m)")
            return True
        return False

    def try_repair(self, events: List[str]) -> bool:
        if self.repaired >= 3:
            return False
        spec = REPAIRS[self.repaired]
        if self.pay(spec["cost"]):
            self.repaired += 1
            events.append(f"修船[{spec['name']}] ({self.repaired}/3)")
            return True
        return False


def _pack_add(bag: Dict[str, int], item: str, qty: int, max_w: float, max_v: int) -> int:
    """Strictly respect Catalog.ATTRS weight & volume limits during each dive."""
    cur_w = sum(ITEM_MASS_VOL[k][0] * v for k, v in bag.items())
    cur_v = sum(ITEM_MASS_VOL[k][1] * v for k, v in bag.items())
    uw, uv = ITEM_MASS_VOL[item]
    fit_w = int((max_w - cur_w + 1e-9) // uw)
    fit_v = int((max_v - cur_v) // uv)
    add = max(0, min(qty, fit_w, fit_v))
    if add > 0:
        bag[item] = bag.get(item, 0) + add
    return add


def _unlock_relays_for_stratum(st: CampaignState, sid: int, weighted_fog_ratio: float, events: List[str]) -> None:
    """Unlock Center -> West -> East anchor relays as player explores across the 1,000m wings."""
    order = [f"s{sid}_c", f"s{sid}_w", f"s{sid}_e"]
    thresholds = [0.10, 0.24, 0.38]
    for rid, thresh in zip(order, thresholds):
        if rid not in st.relays_unlocked and weighted_fog_ratio >= thresh:
            st.relays_unlocked.append(rid)
            st.discoveries.append(f"relay/{rid}")
            events.append(f"锚点激活[{rid}]({len(st.relays_unlocked)}/15)")


def simulate_dive_haul(st: CampaignState, events: List[str]) -> int:
    """Deterministic expedition haul + 1,000m wing fog, relay, mid-boss & landmark exploration."""
    # Respect story stratum progression: player explores current stratum's West/East wings,
    # activates all 3 anchor relays, defeats the stratum mid-boss, and finishes its 3 story
    # quests before pushing into the next stratum.
    reach_m = st.max_reachable_depth_m()
    oxy_cap_m = 210 + (st.gear["oxygen"] - 1) * 420 + (st.gear["drill"] - 1) * 160 + st.repaired * 140
    target_cap = min(reach_m, oxy_cap_m)
    if "story_rope_lv2" not in st.story_quests or "tortoise" not in st.midbosses_defeated or "s1_e" not in st.relays_unlocked:
        target_cap = min(target_cap, 260)
    elif "story_rope_lv3" not in st.story_quests or "jelly" not in st.midbosses_defeated or "s2_e" not in st.relays_unlocked:
        target_cap = min(target_cap, 620)
    elif "story_rope_lv4" not in st.story_quests or "chronomoth" not in st.midbosses_defeated or "s3_e" not in st.relays_unlocked:
        target_cap = min(target_cap, 1100)
    elif "story_s4_sanctum" not in st.story_quests or "arachnid" not in st.midbosses_defeated or "s4_e" not in st.relays_unlocked:
        target_cap = min(target_cap, 1560)

    step_limit = max(95, st.deepest_m + 65 + st.gear["drill"] * 22)
    dive_depth = min(target_cap, step_limit)
    if reach_m >= 1950 and st.gear["oxygen"] >= 4 and st.deepest_m >= 1500 and "story_s4_sanctum" in st.story_quests and "arachnid" in st.midbosses_defeated:
        dive_depth = min(reach_m, max(1660, min(1920, st.deepest_m + 55)))

    prev_deepest_stratum = stratum_for_depth(st.deepest_m)
    new_stratum = stratum_for_depth(dive_depth)
    if new_stratum > prev_deepest_stratum:
        for s_exit in range(prev_deepest_stratum, new_stratum):
            if s_exit not in st.stratum_exit_pct:
                st.stratum_exit_pct[s_exit] = st.stratum_pct(s_exit)
        if new_stratum not in st.stratum_entered_day:
            st.stratum_entered_day[new_stratum] = st.day

    st.deepest_m = max(st.deepest_m, dive_depth)

    # Prioritize charting the stratum of the next active story quest or missing wing relay/mid-boss
    frontier = stratum_for_depth(dive_depth)
    for sid_check in range(1, 6):
        rel_done = sum(1 for r in st.relays_unlocked if r.startswith(f"s{sid_check}_")) == 3
        mb_id = STRATA_BY_ID[sid_check].get("midboss")
        mb_done = (mb_id is None) or (mb_id in st.midbosses_defeated)
        q_done = all(qid in st.story_quests for qid in STRATA_BY_ID[sid_check]["story_quests"])
        if not (rel_done and mb_done and q_done):
            frontier = min(frontier, sid_check)
            break

    band_cap = STRATA_BY_ID[frontier]["band_tiles"]
    # Realistic unique lateral tiles charted per ~5-minute expedition across 401-tile (1,000m) width,
    # accounting for backtracking, environmental puzzles, combat & foraging runs (~100-185 tiles/dive)
    stratum_relays = sum(1 for r in st.relays_unlocked if r.startswith(f"s{frontier}_"))
    new_tiles = 76 + st.gear["oxygen"] * 10 + st.gear["drill"] * 8 + stratum_relays * 10
    if st.stratum_pct(frontier) >= STRATA_BY_ID[frontier]["target_pct"] + 12:
        new_tiles = int(new_tiles * 0.50)

    # Central shaft (|x| <= 14) weighted 0.35x; lateral wings weighted 1.0x
    if st.stratum_shaft_fog[frontier] < 200:
        shaft_add = min(200 - st.stratum_shaft_fog[frontier], int(new_tiles * 0.25))
        st.stratum_shaft_fog[frontier] += shaft_add
    eff_cap = int(band_cap * 0.62) + st.stratum_shaft_fog[frontier]
    if st.stratum_fog[frontier] < eff_cap:
        st.stratum_fog[frontier] = min(eff_cap, st.stratum_fog[frontier] + new_tiles)

    weighted_fog_now = (
        max(0, st.stratum_fog[frontier] - st.stratum_shaft_fog[frontier])
        + st.stratum_shaft_fog[frontier] * SHAFT_FOG_WEIGHT
    )
    fog_ratio_now = weighted_fog_now / float(band_cap)
    _unlock_relays_for_stratum(st, frontier, fog_ratio_now, events)

    # Progressive landmark discoveries (ruins/events) as lateral fog grows
    lm_cap = max(1, STRATA_BY_ID[frontier]["landmarks_total"] - (1 if frontier <= 4 else 0))
    for step_idx, thresh in enumerate([0.16, 0.26, 0.36, 0.48], start=1):
        if step_idx <= lm_cap and fog_ratio_now >= thresh and st.stratum_landmarks[frontier] < step_idx and frontier <= 4:
            st.stratum_landmarks[frontier] = step_idx

    max_w = PACK_WEIGHT[st.gear["pack"] - 1]
    max_v = PACK_VOLUME[st.gear["pack"] - 1]
    bag: Dict[str, int] = {}

    haul_plan: List[Tuple[str, int]] = []
    if st.count("stone") < 6:
        haul_plan.append(("stone", 3))
    if st.count("ore") < 6:
        haul_plan.append(("ore", 3))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["relic"]:
        haul_plan.append(("relic", 1 if st.day % 2 == 0 or dive_depth >= 1500 else 0))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["chip"]:
        haul_plan.append(("chip", 1 if dive_depth < 1200 else 2))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["crystal"]:
        haul_plan.append(("crystal", 2 if dive_depth < 800 else 3))
    elif FIRST_CRYSTAL_OUTCROP_M[0] <= dive_depth < MATERIAL_DEPTH_FLOORS_M["crystal"] and st.count("crystal") < 1 and "story_rope_lv2" not in st.story_quests:
        haul_plan.append(("crystal", 1))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["eel"]:
        haul_plan.append(("eel", 3 if st.shop["stove"] >= 1 else 2))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["spice"]:
        haul_plan.append(("spice", 3 if st.shop["stove"] >= 1 else 2))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["meat"]:
        haul_plan.append(("meat", 3))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["cap"]:
        haul_plan.append(("cap", 4))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["ore"]:
        haul_plan.append(("ore", 2))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["stone"]:
        haul_plan.append(("stone", 2))

    for item, want in haul_plan:
        if want > 0:
            _pack_add(bag, item, want, max_w, max_v)
    for item, qty in bag.items():
        st.give(item, qty)

    # Buy consumable med/air/ammo supplies before deep dives (credit sink)
    if dive_depth >= 500 and st.credits >= 90:
        st.pay({"credits": 38})

    # Depth events & special wing harvest beds
    if dive_depth >= 460 and "event/fossil" not in st.discoveries:
        f_item, f_qty = DEPTH_EVENT_PRIZES["fossil"]
        st.give(f_item, f_qty)
        st.discoveries.append("event/fossil")
        events.append(f"遗迹琥珀鱼龙({f_item}×{f_qty})")
    if dive_depth >= 560 and "story_rope_lv3" not in st.story_quests and st.count("pearls") == 0:
        st.give("pearls", 1)
        if "harvest/pearls" not in st.discoveries:
            st.discoveries.append("harvest/pearls")
        events.append("采集月白蚌(S2西560m)")
    if dive_depth >= 960 and st.prot["mask"] >= 1 and (
        "harvest/antitoxin" not in st.discoveries or (st.count("antitoxin") == 0 and (st.bit == 4 or "story_rope_lv4" not in st.story_quests))
    ):
        st.give("antitoxin", 1)
        if "harvest/antitoxin" not in st.discoveries:
            st.discoveries.append("harvest/antitoxin")
        events.append("采集毒沼琥珀(S3东940m)")
    if dive_depth >= 1480 and "harvest/cinder" not in st.discoveries:
        st.give("cinder", 1)
        st.discoveries.append("harvest/cinder")
        events.append("采集焰心果(S4西1480m)")

    # 4 Stratum Wing Mid-Bosses (once stratum wing relay or depth reached)
    if dive_depth >= 210 and "tortoise" not in st.midbosses_defeated and "s1_e" in st.relays_unlocked and st.gear["blade"] >= 2:
        st.midbosses_defeated["tortoise"] = st.day
        st.discoveries.append("midboss/tortoise")
        st.stratum_landmarks[1] = min(STRATA_BY_ID[1]["landmarks_total"], st.stratum_landmarks[1] + 1)
        for k, v in MIDBOSS_SPECS["tortoise"]["drops"].items():
            st.give(k, v)
        events.append("击破中头目[巨型苔背龟]")
    elif dive_depth >= 570 and "jelly" not in st.midbosses_defeated and "s2_w" in st.relays_unlocked and st.gear["blade"] >= 2:
        st.midbosses_defeated["jelly"] = st.day
        st.discoveries.append("midboss/jelly")
        st.stratum_landmarks[2] = min(STRATA_BY_ID[2]["landmarks_total"], st.stratum_landmarks[2] + 1)
        for k, v in MIDBOSS_SPECS["jelly"]["drops"].items():
            st.give(k, v)
        events.append("击破中头目[月潮伞母]")
    elif dive_depth >= 1020 and "chronomoth" not in st.midbosses_defeated and "s3_e" in st.relays_unlocked and st.gear["blade"] >= 3 and st.prot["mask"] >= 1:
        st.midbosses_defeated["chronomoth"] = st.day
        st.discoveries.append("midboss/chronomoth")
        st.stratum_landmarks[3] = min(STRATA_BY_ID[3]["landmarks_total"], st.stratum_landmarks[3] + 1)
        for k, v in MIDBOSS_SPECS["chronomoth"]["drops"].items():
            st.give(k, v)
        events.append("击破中头目[双秒蝶后]")
    elif dive_depth >= 1460 and "arachnid" not in st.midbosses_defeated and "s4_e" in st.relays_unlocked and st.gear["blade"] >= 4 and st.prot["rod"] >= 1:
        st.midbosses_defeated["arachnid"] = st.day
        st.discoveries.append("midboss/arachnid")
        st.stratum_landmarks[4] = min(STRATA_BY_ID[4]["landmarks_total"], st.stratum_landmarks[4] + 1)
        for k, v in MIDBOSS_SPECS["arachnid"]["drops"].items():
            st.give(k, v)
        events.append("击破中头目[雷霆机枢蜘蛛]")

    # 3 Classic Elites for ship parts & carapaces
    if dive_depth >= 320 and st.gear["blade"] >= 2 and st.count("carapace") < 2 and (st.repaired < 1 or st.bit < 2):
        st.give("carapace", 1)
        if st.repaired == 0 and st.count("servo") == 0:
            st.give("servo", 1)
            events.append("击败镜钳岩蟹(+甲核+伺服器)")
        else:
            events.append("再战镜钳岩蟹(+甲核)")
    elif (
        dive_depth >= 760
        and st.gear["blade"] >= 3
        and st.gear["armor"] >= 2
        and st.prot["mask"] >= 1
        and st.count("carapace") < 2
        and (st.repaired < 2 or st.bit < 4)
    ):
        st.give("carapace", 1)
        if st.repaired <= 1 and st.count("gyro") == 0:
            st.give("gyro", 1)
            events.append("击败逐金鼹王(+甲核+陀螺)")
        else:
            events.append("再战逐金鼹王(+甲核)")
    elif (
        dive_depth >= 1240
        and st.gear["blade"] >= 4
        and st.gear["armor"] >= 3
        and st.prot["shell"] >= 1
        and st.count("carapace") < 2
        and (st.repaired < 3 or st.bit < 6 or st.modules["ward"] < 4)
    ):
        st.give("carapace", 1)
        if st.repaired <= 2 and st.count("igniter") == 0:
            st.give("igniter", 1)
            events.append("击败焚脉傀儡(+甲核+点火线圈)")
        else:
            events.append("再战焚脉傀儡(+甲核)")

    # 3-Phase Final Sanctum Boss encounter once S5 altars cleared + Master Gear ready
    if (
        not st.boss_dead
        and dive_depth >= 1880
        and "story_s5_altars" in st.story_quests
        and st.clues >= 3
        and st.gear["armor"] >= 5
        and st.gear["blade"] >= 5
        and st.modules["ward"] >= 4
        and st.gems_owned >= 4
    ):
        st.boss_dead = True
        st.stratum_landmarks[5] = 1
        st.discoveries.append("boss")
        st.give("core", 1)
        events.append("击败三阶段古门守卫(+地心焰)")

    # Camp courier regular customer order
    if st.day % 3 == 0 and st.count("stone") >= 3:
        st.pay({"stone": 3})
        st.give("credits", 38)
        st.rep = min(100, st.rep + 2)

    return dive_depth


def simulate_night_diner(st: CampaignState, events: List[str]) -> Tuple[int, str, int, str]:
    """Simulate evening diner service across all 15 Stratum Dishes + 3 Special Diner Nights."""
    night_event = special_night_type(st.day, st.repaired, st.farewell_banquet_done)
    if night_event:
        st.special_nights_seen[night_event] = st.special_nights_seen.get(night_event, 0) + 1
        events.append(f"特色夜[{SPECIAL_NIGHT_LABELS[night_event]}]")

    seats = 3 + st.shop["seats"]
    hangar = st.shop["hangar"]
    guests = 2 * seats + hangar + (2 if night_event == "caravan_feast" else 0)
    stove_lv = st.shop["stove"]

    # Prefer cooking newly unlocked dishes at least once for menu variety, then highest sell price
    available = [d for d in STRATUM_DISH_IDS if RECIPES[d]["stove"] <= stove_lv]
    # Rotate un-cooked recipes up front so all 15 stratum dishes are realistically served over the campaign
    def _dish_priority(d: str) -> Tuple[int, int]:
        # Don't burn crystal in recipes while crystal stock is needed for upgrades (< 5)
        if RECIPES[d]["cost"].get("crystal", 0) > 0 and st.count("crystal") < 5:
            return (-1, 0)
        unseen_bonus = 1 if st.dish_cooked.get(d, 0) == 0 else 0
        return (unseen_bonus, dish_sell_price(d, st.dish_cooked.get(d, 0), True, night_event))

    available.sort(key=_dish_priority, reverse=True)
    special = "bread"
    for d in available:
        if RECIPES[d]["cost"].get("crystal", 0) > 0 and st.count("crystal") < 5:
            continue
        if st.has(RECIPES[d]["cost"]):
            special = d
            break

    earned = 0
    aliens = 0
    for g in range(guests):
        dish = special if (special != "bread" and st.has(RECIPES[special]["cost"])) else None
        if dish is None:
            for d in available:
                if RECIPES[d]["cost"].get("crystal", 0) > 0 and st.count("crystal") < 5:
                    continue
                if st.has(RECIPES[d]["cost"]):
                    dish = d
                    break
        if dish is None:
            dish = "bread"
        else:
            st.pay(RECIPES[dish]["cost"])

        cur_cooked = st.dish_cooked.get(dish, 0)
        cur_lv = dish_level(cur_cooked)
        base = dish_sell_price(dish, cur_cooked, dish == special, night_event)
        tip = max(1, round(base * (0.08 + 0.0015 * st.rep)))
        is_alien = (hangar > 0 and (g % (4 if hangar == 1 else 2) == 0)) or (night_event == "caravan_feast" and g >= guests - 2)
        if is_alien:
            tip += max(2, round(base * 0.30))
            aliens += 1
        if dish != "bread" and cur_lv > 1:
            tip += max(1, round(base * MASTERY_TIP_STEP * (cur_lv - 1)))
        if night_event == "critic_raid" and dish == special and dish != "bread":
            tip += max(2, round(tip * 0.55))
            st.rep = min(100, st.rep + 1)
        elif night_event == "farewell_banquet":
            tip += max(3, round(tip * 0.50))

        earned += base + tip
        st.dish_cooked[dish] = cur_cooked + 1

    st.give("credits", earned)
    st.rep = min(100, st.rep + min(4, guests // 2))
    yeast = guests // 3
    st.give("yeast", yeast)

    if st.clues < 3 and guests >= 3:
        if st.clues < 2 or aliens > 0:
            st.clues += 1
            events.append(f"获得古门情报({st.clues}/3)")

    while st.repaired >= 2 and st.fuel < 6 and st.count("yeast") >= 1:
        st.pay({"yeast": 1})
        st.fuel = min(12, st.fuel + 2)

    if night_event == "farewell_banquet":
        st.farewell_banquet_done = True
        if "story_s5_banquet" not in st.story_quests:
            st.story_quests["story_s5_banquet"] = st.day
            st.give("credits", STORY_QUESTS["story_s5_banquet"]["reward_credits"])
            events.append("主线[星港告别盛宴](告别夜自动结算, +520cr)")
        if "ch6_farewell_banquet" not in st.comics_seen:
            st.comics_seen.append("ch6_farewell_banquet")
            events.append("漫画[ch6_farewell_banquet]")

    return earned, special, dish_level(st.dish_cooked.get(special, 0)), night_event


def run_10h_campaign() -> Tuple[List[dict], CampaignState, List[str]]:
    """Run a realistic 10-hour Story Mode campaign (~60-72 days) and verify all v0.32.0 invariants."""
    st = CampaignState()
    daily_log = []
    failures = []

    for day in range(1, 76):
        st.day = day
        events: List[str] = []

        # Morning preparation
        st.try_deliver_story_quests(events)
        st.try_repair(events)

        # Calmer surface caravan cadence (Days 2/4/8/10 have no merchant; 1.50x emergency markup)
        caravan_kind = surface_merchant_kind(day)
        if caravan_kind is not None:
            for item_id in SURFACE_CARAVAN_GOODS[caravan_kind]:
                if not shop_item_allowed(st, item_id, on_surface=True):
                    continue
                if item_id in ("stone", "ore") and st.count(item_id) < 2 and st.credits >= SURFACE_RAW_PRICES[item_id] + 45:
                    qty = min(SURFACE_QUOTAS[item_id], 1)
                    if st.pay({"credits": SURFACE_RAW_PRICES[item_id] * qty}):
                        st.give(item_id, qty)
                        events.append(f"地表商队急购{item_id}×{qty}(-{SURFACE_RAW_PRICES[item_id] * qty}cr)")

        # Depth & survival progression (Bit Lv1-8, Rope Lv2-5, Protection Lv1-3)
        st.try_upgrade_bit(events)
        st.try_upgrade_gear("rope", events)
        if st.bit >= 2 and st.prot["mask"] < 2:
            st.try_upgrade_prot("mask", events)
        if st.bit >= 3 and st.prot["rod"] < 2:
            st.try_upgrade_prot("rod", events)
        if st.bit >= 4 and st.prot["shell"] < 2:
            st.try_upgrade_prot("shell", events)

        # Diner infrastructure
        if st.shop["stove"] == 0:
            st.try_upgrade_shop("stove", events)
        if st.clues >= 1 and st.shop["hangar"] == 0:
            st.try_upgrade_shop("hangar", events)
        if st.shop["seats"] == 0 and st.credits >= 140:
            st.try_upgrade_shop("seats", events)
        if st.day >= 18 and st.shop["stove"] == 1:
            st.try_upgrade_shop("stove", events)
        if st.day >= 22 and st.shop["cook"] == 0:
            st.try_upgrade_shop("cook", events)
        if st.day >= 25 and st.shop["guard"] == 0:
            st.try_upgrade_shop("guard", events)
        if st.day >= 28 and st.shop["seats"] == 1:
            st.try_upgrade_shop("seats", events)
        if st.day >= 36 and st.shop["hangar"] == 1:
            st.try_upgrade_shop("hangar", events)
        if st.day >= 40 and st.shop["cook"] == 1:
            st.try_upgrade_shop("cook", events)
        if st.day >= 44 and st.shop["guard"] == 1:
            st.try_upgrade_shop("guard", events)

        # Core gear Lv1->Lv5 & Arsenal modules (max 1-2 upgrades/day for realistic pacing)
        upgrades_today = 0
        for gid in ["blade", "armor", "oxygen", "pack", "drill", "pulse"]:
            if upgrades_today >= 1:
                break
            # Pace Lv5 Master Gear into late S4 / S5
            if st.gear[gid] == 4 and "story_s4_sanctum" not in st.story_quests:
                continue
            if st.try_upgrade_gear(gid, events):
                upgrades_today += 1
        for mid in ["ward", "overdrive"]:
            if st.modules[mid] < min(4, st.gear["armor"]):
                st.try_upgrade_module(mid, events)

        # Buy elemental weapon gems (4 tiers across S1-S4)
        gem_prices = [120, 175, 240, 295]
        if st.gems_owned < 4 and st.deepest_m >= [240, 520, 960, 1420][st.gems_owned]:
            gprice = gem_prices[st.gems_owned]
            if st.pay({"credits": gprice}):
                st.gems_owned += 1
                events.append(f"元素宝石 T{st.gems_owned}(-{gprice}cr)")

        # Daytime expedition
        dive_depth = simulate_dive_haul(st, events)

        # Post-dive camp turn-ins
        st.try_deliver_story_quests(events)
        st.try_repair(events)

        # Evening diner service
        night_income, special, spec_lv, night_event = simulate_night_diner(st, events)

        # Track realistic playtime minutes
        cur_stratum = stratum_for_depth(dive_depth)
        day_min = day_playtime_minutes(cur_stratum, night_event, len(events))
        st.total_playtime_min = round(st.total_playtime_min + day_min, 2)

        # Strict anti-skip checks on Day 1-3
        if day == 1 and st.gear["rope"] > 1:
            failures.append(f"Day 1 skipped Rope Lv2 gate! rope={st.gear['rope']}")
        if day == 1 and st.bit > 0:
            failures.append(f"Day 1 skipped Bit Lv1 survey gate! bit={st.bit}")
        if day <= 3 and st.gear["rope"] >= 3:
            failures.append(f"Day {day} skipped to Rope Lv3 too early!")
        if day <= 3 and st.deepest_m >= 700:
            failures.append(f"Day {day} reached {st.deepest_m}m (>=700m) too early!")

        daily_log.append({
            "day": day,
            "dive_m": dive_depth,
            "deepest_m": st.deepest_m,
            "explore_pct": st.overall_explore_pct(),
            "strata_str": "/".join(f"{st.stratum_pct(i)}" for i in range(1, 6)),
            "relays": len(st.relays_unlocked),
            "rope": st.gear["rope"],
            "bit": st.bit,
            "armor": st.gear["armor"],
            "blade": st.gear["blade"],
            "dish": RECIPES[special]["name"],
            "dish_lv": spec_lv,
            "night_event": night_event,
            "night_income": night_income,
            "credits_end": st.credits,
            "repaired": st.repaired,
            "day_min": day_min,
            "cum_hours": round(st.total_playtime_min / 60.0, 2),
            "events": "; ".join(events) if events else "常规横探与营业",
        })

        # Stop cleanly once full Story Mode campaign is cleared (all 15 quests, 15 relays, Boss, 3/3 repair, farewell banquet, fuel >= 3)
        if (
            len(st.story_quests) == len(STORY_ORDER)
            and len(st.relays_unlocked) == len(ANCHOR_RELAYS)
            and st.boss_dead
            and st.repaired >= 3
            and st.farewell_banquet_done
            and st.fuel >= 3
            and st.gear["rope"] >= 5
            and st.gear["armor"] >= 5
            and st.gear["blade"] >= 5
        ):
            st.clear_day = day
            break

    if st.clear_day == 0:
        st.clear_day = st.day

    # 1. Verify 10-hour pacing window (60-72 days, 9.5-10.5 hours)
    total_hours = st.total_playtime_min / 60.0
    if not (TARGET_DAYS_MIN <= st.clear_day <= TARGET_DAYS_MAX):
        failures.append(f"Campaign clear day {st.clear_day} outside target [{TARGET_DAYS_MIN}, {TARGET_DAYS_MAX}] days")
    if not (TARGET_HOURS_MIN <= total_hours <= TARGET_HOURS_MAX):
        failures.append(f"Campaign playtime {total_hours:.2f}h outside target [{TARGET_HOURS_MIN}, {TARGET_HOURS_MAX}]h")

    # 2. Verify all 15 Story Quests unlock smoothly in strict order
    prev_day = 0
    for qid in STORY_ORDER:
        if qid not in st.story_quests:
            failures.append(f"Never unlocked {qid} within campaign")
        else:
            qday = st.story_quests[qid]
            if qday < prev_day:
                failures.append(f"Story quest {qid} completed out of order (Day {qday} < Day {prev_day})")
            prev_day = qday

    # 3. Verify every stratum S1..S4 had 35%-70% exploration before advancing across 1,000m width
    gate_min_by_stratum = {1: 35, 2: 40, 3: 42, 4: 42}
    for sid in range(1, 5):
        exit_pct = st.stratum_exit_pct.get(sid, st.stratum_pct(sid))
        req_pct = gate_min_by_stratum[sid]
        if not (req_pct <= exit_pct <= 70):
            failures.append(
                f"Stratum S{sid} exploration on advancing ({exit_pct}%) outside [{req_pct}%, 70%] target window"
            )
    s5_pct = st.stratum_pct(5)
    if s5_pct < STRATA_BY_ID[5]["target_pct"]:
        failures.append(f"Stratum S5 final exploration ({s5_pct}%) < {STRATA_BY_ID[5]['target_pct']}%")

    # 4. Verify all 15 Anchor Relays, 4 Mid-Bosses, Lv5 Master Gear, 3 Special Nights, Boss & Repair
    if len(st.relays_unlocked) < len(ANCHOR_RELAYS):
        failures.append(f"Only {len(st.relays_unlocked)}/15 Anchor Relays unlocked")
    if len(st.midbosses_defeated) < len(MIDBOSS_SPECS):
        failures.append(f"Only {len(st.midbosses_defeated)}/4 Stratum Mid-Bosses defeated")
    for sn in SPECIAL_NIGHT_LABELS:
        if st.special_nights_seen.get(sn, 0) <= 0:
            failures.append(f"Special Diner Night '{sn}' never triggered during campaign")
    if st.gear["rope"] < 5 or st.gear["armor"] < 5 or st.gear["blade"] < 5:
        failures.append(f"Master Lv5 gear incomplete: rope={st.gear['rope']} armor={st.gear['armor']} blade={st.gear['blade']}")
    if st.bit < 7:
        failures.append(f"Deep Pressure Shield only reached Lv{st.bit}")
    if not st.boss_dead:
        failures.append("3-Phase Sanctum Guardian Boss not defeated")
    if st.repaired < 3:
        failures.append(f"Ship repair only reached {st.repaired}/3")
    if st.fuel < 3:
        failures.append(f"Insufficient launch fuel ({st.fuel} < 3)")
    dishes_served = sum(1 for d in STRATUM_DISH_IDS if st.dish_cooked.get(d, 0) > 0)
    if dishes_served < len(STRATUM_DISH_IDS):
        missing = [d for d in STRATUM_DISH_IDS if st.dish_cooked.get(d, 0) == 0]
        failures.append(f"Not all 15 stratum dishes cooked during campaign (missing: {missing})")

    return daily_log, st, failures


def verify_sequence_break_guard(
    boss_summary: dict,
    midboss_rows: List[dict],
    dish_rows: List[dict],
    final_st: CampaignState,
) -> List[dict]:
    """Prove straight-shaft rushing, Day-1 skips, early chip/relic leaks, money loops & soft-locks are blocked."""
    checks = []

    # 1. Straight-down vertical shaft (12 cols, |x| <= 14 weighted 0.35x) on 401x400 yields < 25% across S1..S5
    shaft_pcts = {
        1: compute_stratum_pct(1, 60 * 12, 0, 300, shaft_tiles=60 * 12),
        2: compute_stratum_pct(2, 80 * 12, 0, 700, shaft_tiles=80 * 12),
        3: compute_stratum_pct(3, 100 * 12, 0, 1200, shaft_tiles=100 * 12),
        4: compute_stratum_pct(4, 80 * 12, 0, 1600, shaft_tiles=80 * 12),
        5: compute_stratum_pct(5, 80 * 12, 0, 2000, shaft_tiles=80 * 12),
    }
    shaft_ok = all(pct < 25 for pct in shaft_pcts.values())
    checks.append({
        "check": (
            f"401×400（1,000m宽）单井直钻中心井筒(|x|<=14 按 0.35× 折算) 全层探索度 < 25%："
            f"S1={shaft_pcts[1]}% S2={shaft_pcts[2]}% S3={shaft_pcts[3]}% S4={shaft_pcts[4]}% S5={shaft_pcts[5]}%"
        ),
        "pass": shaft_ok,
    })

    # 2. Infinite credits + materials on Day 1 cannot bypass story_s1_survey (bit Lv1) or story_rope_lv2 (rope Lv2)
    st = CampaignState()
    st.credits = 99999
    for k in ("stone", "ore", "crystal", "cap"):
        st.give(k, 30)
    bit1_blocked = not st.try_upgrade_bit([]) and st.bit_lock_reason() == "locked:story_s1_survey"
    rope2_blocked = not st.try_upgrade_gear("rope", []) and st.rope_lock_reason() == "locked:story_rope_lv2"
    checks.append({
        "check": "Day 1 即使满星币满材料，未完成主线「表层勘探图谱」「老友的信号样本」无法升抗压罩 Lv1 / 牵引绳 Lv2",
        "pass": bit1_blocked and rope2_blocked,
    })

    # 3. Depth floor invariant: zero chip below 800m, zero relic below 1200m, Day 1 zero late ore
    floor_ok = (
        MATERIAL_DEPTH_FLOORS_M["chip"] >= 800
        and MATERIAL_DEPTH_BANDS_M["chip"][0] >= 800
        and MATERIAL_DEPTH_FLOORS_M["relic"] >= 1200
        and MATERIAL_DEPTH_BANDS_M["relic"][0] >= 1200
        and MATERIAL_DEPTH_FLOORS_M["crystal"] >= 340
        and FIRST_CRYSTAL_OUTCROP_M[0] >= 240
    )
    st2 = CampaignState()
    simulate_dive_haul(st2, [])
    no_day1_late_ore = st2.count("crystal") == 0 and st2.count("chip") == 0 and st2.count("relic") == 0
    checks.append({
        "check": "深度下限严守：800m 以下严禁产出模组(chip)，1200m 以下严禁产出遗物(relic)，Day 1 无蓝晶/模组/遗物",
        "pass": floor_ok and no_day1_late_ore,
    })

    # 4. Sequential 15-quest interlock check (S1 -> S2 -> S3 antitoxin -> S4 Rope Lv5 & Bit Lv7-8)
    st.deepest_m = 220
    st.stratum_fog[1] = 2400  # lateral fog across 3400 band -> 38.8% + 5.9% depth = 45%
    st.try_deliver_story_quests([])
    ok_s1 = all(q in st.story_quests for q in ("story_s1_lightroot", "story_s1_survey", "story_rope_lv2"))
    ok_bit1 = st.try_upgrade_bit([])
    ok_rope2 = st.try_upgrade_gear("rope", [])
    rope3_locked = not st.try_upgrade_gear("rope", []) and st.rope_lock_reason() == "locked:story_rope_lv3"

    st_r4 = CampaignState(
        deepest_m=960,
        story_quests={q: i + 1 for i, q in enumerate(STORY_ORDER[:8])},
        stock={"antitoxin": 1, "chip": 5, "crystal": 5},
    )
    st_r4.stratum_fog[3] = 4300  # lateral fog across 6000 band -> 39.4% + 8% quests + 4.2% depth = 52%
    st_r4.try_deliver_story_quests([])
    r4_blocked_no_disc = "story_rope_lv4" not in st_r4.story_quests
    st_r4.discoveries.append("harvest/antitoxin")
    st_r4.try_deliver_story_quests([])
    r4_ok_with_disc = "story_rope_lv4" in st_r4.story_quests

    st_r5 = CampaignState(bit=6, gear={**{k: 4 for k in GEAR_COSTS}})
    r5_b7_locked = st_r5.rope_lock_reason() == "locked:story_s4_sanctum" and st_r5.bit_lock_reason() == "locked:story_s4_sanctum"
    st_r5.story_quests["story_s4_sanctum"] = 50
    r5_b7_unlocked = st_r5.rope_lock_reason() == "" and st_r5.bit_lock_reason() == ""

    checks.append({
        "check": "15 主线互锁校验：S1(≥45%)解锁绳2、未探S2(≥48%)锁绳3、缺毒沼琥珀锁绳4、主线12「古械圣殿密匙」解锁抗压罩7–8级与绳5级",
        "pass": ok_s1 and ok_bit1 and ok_rope2 and rope3_locked and r4_blocked_no_disc and r4_ok_with_disc and r5_b7_locked and r5_b7_unlocked,
    })

    # 5. Zero circular dependencies across all 15 quests + 15 relays + 6 comics
    order_days = [final_st.story_quests.get(q, -1) for q in STORY_ORDER]
    expected_comics = ["ch1_call", "ch2_rope_lv2", "ch5_sanctum_seals", "ch3_ancient_gate", "ch4_finale", "ch6_farewell_banquet"]
    no_circular_deps = (
        len(order_days) == 15
        and all(d > 0 for d in order_days)
        and all(order_days[i] <= order_days[i + 1] for i in range(len(order_days) - 1))
        and len(final_st.relays_unlocked) == 15
        and all(c in final_st.comics_seen for c in expected_comics)
    )
    checks.append({
        "check": f"15 主线 + 15 锚点 + 6 章节漫画无环路闭环：通关日 Day {final_st.clear_day}，中继 {len(final_st.relays_unlocked)}/15",
        "pass": no_circular_deps,
    })

    # 6. 10-Hour Story Mode pacing window
    total_hours = final_st.total_playtime_min / 60.0
    avg_day_min = final_st.total_playtime_min / max(1, final_st.clear_day)
    pacing_ok = (TARGET_DAYS_MIN <= final_st.clear_day <= TARGET_DAYS_MAX) and (TARGET_HOURS_MIN <= total_hours <= TARGET_HOURS_MAX)
    checks.append({
        "check": (
            f"10 小时剧情战役节奏校验：Day {final_st.clear_day} 通关（目标 60–72 日），"
            f"日均 {avg_day_min:.2f} 分钟，总时长 {total_hours:.2f} 小时（目标 9.5–10.5 小时）"
        ),
        "pass": pacing_ok,
    })

    # 7. All 15 Stratum Dishes + Mastery Lv1->Lv5 (1.00x->1.90x) & ZERO infinite money exploit
    all_dishes_ok = len(dish_rows) == 15 and all(r["ok"] for r in dish_rows)
    banquet_lv1 = dish_sell_price("abyssal_banquet", 0, False)
    banquet_lv5 = dish_sell_price("abyssal_banquet", 28, False)
    feast_lv1 = dish_sell_price("feast", 0, False)
    feast_lv5 = dish_sell_price("feast", 28, False)
    checks.append({
        "check": (
            f"15 道地层料理 + Lv1→Lv5 熟练度 (1.00×→1.90×) 与防刷钱校验：全 15 菜基础价 ≤ 地表急购价且限购防套利 "
            f"(地心盛宴 {feast_lv1}→{feast_lv5}，深渊星海满汉全席 {banquet_lv1}→{banquet_lv5})"
        ),
        "pass": all_dishes_ok and banquet_lv1 == 165 and banquet_lv5 == 314 and feast_lv1 == 80 and feast_lv5 == 152,
    })

    # 8. 4 Stratum Mid-Bosses + 3-Phase Final Sanctum Boss TTK, HTD & O2 margin
    mb_ok = len(midboss_rows) == 4 and all(r["ok"] for r in midboss_rows)
    checks.append({
        "check": (
            f"4 大地层中头目 + 三阶段古门守卫校验：中头目 TTK {[r['mech_ttk_s'] for r in midboss_rows]}s，"
            f"古门守卫 Lv5 TTK={boss_summary['ttk_s']}s / Lv4 TTK={boss_summary['ttk_lv4_s']}s，氧气余量 {boss_summary['o2_margin_s']:+.1f}s"
        ),
        "pass": mb_ok and bool(boss_summary["ok"]),
    })

    # 9. Strict 100% exploration gate across all 5 strata (401x400)
    strict_missing_ok = True
    strict_full_ok = True
    strict_details = []
    for st_cfg in STRATA:
        sid = int(st_cfg["id"])
        band = int(st_cfg["band_tiles"])
        max_m = int(st_cfg["range_m"][1])
        lm_tot = int(st_cfg["landmarks_total"])
        q_tot = len(st_cfg["story_quests"])
        full_pct = compute_stratum_pct(sid, band, lm_tot, max_m, quests_done=q_tot)
        miss_lm_pct = compute_stratum_pct(sid, band, max(0, lm_tot - 1), max_m, quests_done=q_tot)
        miss_q_pct = compute_stratum_pct(sid, band, lm_tot, max_m, quests_done=max(0, q_tot - 1))
        if full_pct != 100:
            strict_full_ok = False
        if miss_lm_pct >= 100 or miss_q_pct >= 100:
            strict_missing_ok = False
        strict_details.append(f"S{sid}(缺地标={miss_lm_pct}%/缺任务={miss_q_pct}%,全齐={full_pct}%)")
    checks.append({
        "check": "401×400 严格 100% 探索门控：" + " ".join(strict_details),
        "pass": strict_missing_ok and strict_full_ok,
    })

    # 10. Direct source + model audit: ZERO early chip / relic progression leaks in S1-S2
    src_leak_ok, src_leak_msg = audit_early_progression_leaks()
    days_1_3_ok = True
    for d in (1, 2, 3):
        st_early = CampaignState(day=d, deepest_m=210)
        for on_surf in (True, False):
            if (
                shop_item_allowed(st_early, "crystal", on_surf)
                or shop_item_allowed(st_early, "chip", on_surf)
                or shop_item_allowed(st_early, "relic", on_surf)
            ):
                days_1_3_ok = False
    relic_never_sold = (
        not shop_item_allowed(final_st, "relic", True)
        and not shop_item_allowed(final_st, "relic", False)
    )
    cadence_ok = [surface_merchant_kind(d) for d in range(1, 13)] == [10, None, 11, None, 10, 11, 10, None, 11, None, 10, 11]
    checks.append({
        "check": f"防 S1–S2 跳级泄漏源码与商队核验（Guard #10）：{src_leak_msg}；遗物永不出售；商队排期与 1.50× 急购溢价无误",
        "pass": src_leak_ok and days_1_3_ok and relic_never_sold and cadence_ok and DEPTH_EVENT_PRIZES["fossil"] == ("crystal", 2),
    })

    # 11. Every stratum S1-S4 exit exploration % across 1,000m width falls inside [35%, 70%]
    exit_pcts = {sid: final_st.stratum_exit_pct.get(sid, -1) for sid in range(1, 5)}
    exit_window_ok = all(35 <= pct <= 70 for pct in exit_pcts.values())
    exit_str = " ".join(f"S{sid}={exit_pcts[sid]}%" for sid in range(1, 5))
    checks.append({
        "check": f"1,000m 分层跨层探索窗口校验（Guard #11）：S1–S4 跨层退出探索度全部落入 [35%, 70%]：{exit_str}",
        "pass": exit_window_ok,
    })

    # 12. All 3 Special Diner Nights verified
    sn_counts = {k: final_st.special_nights_seen.get(k, 0) for k in SPECIAL_NIGHT_LABELS}
    sn_ok = all(v > 0 for v in sn_counts.values())
    checks.append({
        "check": (
            f"三大特色营业夜校验（Guard #12）：美食评审={sn_counts['critic_raid']} 次，"
            f"商队盛宴={sn_counts['caravan_feast']} 次，星港告别盛宴={sn_counts['farewell_banquet']} 次"
        ),
        "pass": sn_ok,
    })

    return checks


def render_markdown_report(
    stratum_rows: List[dict],
    elite_rows: List[dict],
    midboss_rows: List[dict],
    boss_summary: dict,
    dish_rows: List[dict],
    daily_log: List[dict],
    final_st: CampaignState,
    guard_checks: List[dict],
    all_failures: List[str],
) -> str:
    lines: List[str] = []
    total_hours = final_st.total_playtime_min / 60.0
    avg_day_min = final_st.total_playtime_min / max(1, final_st.clear_day)
    lines.append("# Abyssal Kitchen v0.32.0 10 小时 / 1,000m 大世界、15 主线、15 料理与全系统数值平衡模拟报告")
    lines.append("")
    lines.append(
        "> 由 `tools/balance/simulate_progression.py` 确定性模拟生成，全量同步 `v0.32.0` 权威常量："
        "`401×400` 地图（横向 `1,000 m` × 纵深 `2,000 m`）、15 座地层锚点中继（S1–S5 各 3 座）、"
        "15 个互锁主线任务（每层 3 个）、15 道地层料理 + 应急烤饼（Lv1–Lv5 熟练度）、"
        "Lv5 大师级装备（`rope_range` `[120,220,340,520,680]` / 抗压罩 Lv1–Lv8）、"
        "4 大地层翼区中头目（`tortoise` 210 / `jelly` 320 / `chronomoth` 440 / `arachnid` 580）、"
        "三阶段古门守卫与氧气气泡预算、3 大特色营业夜（`critic_raid` / `caravan_feast` / `farewell_banquet`），"
        "并源码级核验 `commissions.gd` / `districts.gd` / `crosscut.gd` / `sites.gd` / `bazaar.gd` S1–S2 零 `chip`/`relic` 提前泄漏。"
    )
    lines.append("")
    status = "ALL BALANCE INVARIANTS PASSED" if not all_failures else f"FAILED ({len(all_failures)} issues)"
    lines.append(
        f"**总体校验结论**：`{status}`  |  **通关周期**：`Day {final_st.clear_day}`（日均 `{avg_day_min:.2f} min`，"
        f"累计 **`{total_hours:.2f} 小时`**）  |  **地层锚点**：`{len(final_st.relays_unlocked)}/15`"
    )
    lines.append("")

    # 1. Per-Stratum Exploration & 15 Anchor Relays
    lines.append("## 1. 五大地层探索度与 1,000m 推进窗口（目标 35%–70%）")
    lines.append("")
    lines.append("| 地层 | 深度区间 | 宽域有效格数 | 锚点中继 | 门槛探索度 | 跨层实际探索度 | 终盘探索度 | 状态 |")
    lines.append("| :--- | :--- | ---: | :---: | ---: | ---: | ---: | :---: |")
    for st in STRATA:
        sid = st["id"]
        exit_pct = final_st.stratum_exit_pct.get(sid, final_st.stratum_pct(sid))
        fin_pct = final_st.stratum_pct(sid)
        rel_cnt = sum(1 for r in final_st.relays_unlocked if r.startswith(f"s{sid}_"))
        ok = (st["target_pct"] <= exit_pct <= 70) if sid <= 4 else (fin_pct >= st["target_pct"])
        lines.append(
            f"| {st['name']} | {st['range_m'][0]}–{st['range_m'][1]} m | {st['band_tiles']} | {rel_cnt}/3 "
            f"| {st['target_pct']}% | {exit_pct}% | {fin_pct}% | {'PASS' if ok else 'FAIL'} |"
        )
    lines.append("")

    # 2. 15 Main Story Quests
    lines.append("## 2. 15 阶段主线任务进度与解锁门控（每层 3 个）")
    lines.append("")
    lines.append("| # | 主线 ID | 任务名 | 地层 | 探索门槛 | 深度要求 | 交付样本 | 解锁奖励 | 赏金 | 模拟完成日 |")
    lines.append("| ---: | :--- | :--- | :---: | ---: | ---: | :--- | :--- | ---: | ---: |")
    for idx, qid in enumerate(STORY_ORDER, start=1):
        spec = STORY_QUESTS[qid]
        cost_s = " + ".join(f"{k}×{v}" for k, v in spec["cost"].items()) if spec["cost"] else "无（告别宴结算）"
        done_day = final_st.story_quests.get(qid, -1)
        lines.append(
            f"| {idx:02d} | `{qid}` | {spec['title']} | S{spec['stratum']} | ≥ {spec['min_explore_pct']}% "
            f"| {spec['min_depth_m']} m | `{cost_s}` | {spec['unlock_label']} | {spec['reward_credits']} 星币 | Day {done_day} |"
        )
    lines.append("")

    # 3. Combat Scaling Matrix (Lv1-Lv5), 4 Mid-Bosses, 3 Elites & 3-Phase Boss
    lines.append("## 3. 五层怪物战力（Lv1–Lv5 大师装）、4 大中头目与三阶段古门守卫")
    lines.append("")
    lines.append("| 地层 | 深度区间 | 难度倍率 | 推荐装等 | 代表怪 | 怪物HP | 怪物ATK | 原始DPS | 代表怪TTK (s) | 同层HTD | 越级HTD | 状态 |")
    lines.append("| :--- | :--- | ---: | :---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | :---: |")
    for r in stratum_rows:
        mark = "PASS" if r["ok"] else "FAIL"
        lines.append(
            f"| {r['stratum']} | {r['range_m']} | {r['scale']:.2f}× | {r['gear_tier']} | {r['rep_mob']} | {r['mob_hp']} | {r['mob_atk']} "
            f"| {r['player_raw_dps']} | {r['rep_ttk_s']:.2f} | {r['htd_tier']:.2f} | {r['htd_under']:.2f} | {mark} |"
        )
    lines.append("")

    lines.append("### 3.1 四大地层翼区中头目（机制弱点战）")
    lines.append("")
    lines.append("| 中头目 | 所属地层 | 坐标深度/横距 | 面板HP | 攻击力 | 破盾机制 | 机制TTK (s) | 硬打TTK (s) | 同层HTD | 状态 |")
    lines.append("| :--- | :--- | ---: | ---: | ---: | :--- | ---: | ---: | ---: | :---: |")
    for mb in midboss_rows:
        hp_label = f"{mb['hp']} (+{mb['pylon_hp']}雷枢)" if mb["pylon_hp"] > 0 else f"{mb['hp']}"
        lines.append(
            f"| {mb['name']} (`{mb['id']}`) | {mb['stratum']} | {mb['depth_m']}m / ±{mb['horiz_m']}m | {hp_label} | {mb['atk']} "
            f"| {mb['mech_label']} | {mb['mech_ttk_s']:.2f} | {mb['brute_ttk_s']:.2f} | {mb['htd_tier']:.2f} | {'PASS' if mb['ok'] else 'FAIL'} |"
        )
    lines.append("")

    lines.append("### 3.2 精英怪与三阶段古门守卫 Boss（含氧气气泡预算）")
    lines.append("")
    lines.append("| 首领名称 | 所在深度 | 面板/池HP | 攻击力 | 预计TTK (s) | 同层HTD | 越级HTD | 氧气净余量 / 阶段切分 | 状态 |")
    lines.append("| :--- | ---: | ---: | ---: | ---: | ---: | ---: | :--- | :---: |")
    for e in elite_rows:
        mark = "PASS" if e["ok"] else "FAIL"
        lines.append(
            f"| {e['name']} | {e['depth_m']} m | {e['eff_hp']} | {e['atk']} "
            f"| {e['ttk_s']:.2f} | {e['htd_tier']:.2f} | {e['htd_under']:.2f} | — | {mark} |"
        )
    b = boss_summary
    p1_s, p2_s, p3_s = b["phase_splits_s"]
    b_mark = "PASS" if b["ok"] else "FAIL"
    lines.append(
        f"| **{b['name']}（三阶段古门守卫）** | {b['depth_m']} m | {b['hp_min']}–**{b['pool_hp']}** | {b['atk']} "
        f"| **Lv5 {b['ttk_s']:.2f}** (Lv4 {b['ttk_lv4_s']:.2f}) | **Lv5 {b['htd_tier']:.2f}** (Lv4 {b['htd_lv4']:.2f}) | **{b['htd_under']:.2f}** "
        f"| **{b['o2_margin_s']:+.1f}s** (P1 {p1_s}s / P2 {p2_s}s / P3 {p3_s}s) | **{b_mark}** |"
    )
    lines.append("")

    # 4. 15 Stratum Dishes + Anti-Exploit Economy Table
    lines.append("## 4. 15 道地层料理熟练度曲线与防刷钱校验")
    lines.append("")
    lines.append("| 菜品 ID | 菜名 | 地层 | 炉灶 | 原料配方 | Lv1 售价 | Lv5 售价(1.90×) | Lv5 招牌(×1.25) | 地表急购成本 | Lv1 急购差价 | 日限购可做 | 战役烹制数 | 状态 |")
    lines.append("| :--- | :--- | :---: | :---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :---: |")
    for d in dish_rows:
        cooked = final_st.dish_cooked.get(d["id"], 0)
        lines.append(
            f"| `{d['id']}` | {d['name']} | S{d['stratum']} | Lv{d['stove']} | `{d['cost_str']}` "
            f"| {d['base_price']} | {d['lv5_price']} | {d['lv5_special_price']} | {d['surface_buy_cost']} "
            f"| {d['lv1_margin']:+d} | ≤{d['max_daily_bought']} 份 | {cooked} 份 | {'PASS' if d['ok'] else 'FAIL'} |"
        )
    lines.append("")

    # 5. Sequence-Break & Invariant Guards
    lines.append("## 5. 防直钻跳关、防提前泄漏与全系统不变量校验（12 项）")
    lines.append("")
    for g in guard_checks:
        lines.append(f"- [{'x' if g['pass'] else ' '}] {g['check']}")
    lines.append("")

    # 6. 10-Hour Campaign Curve (Full Day-by-Day Log)
    lines.append(f"## 6. {final_st.clear_day} 日（{total_hours:.2f} 小时）剧情模式全流程经济、锚点与探索曲线")
    lines.append("")
    lines.append("| 天数 | 累计时长 | 当日下潜 | 最深 | 总探索 | S1/S2/S3/S4/S5% | 锚点 | 绳/罩 | 甲/刃 | 招牌菜 | 晚市收入 | 结余 | 修船 | 里程碑 |")
    lines.append("| ---: | ---: | ---: | ---: | ---: | :---: | :---: | :---: | :---: | :--- | ---: | ---: | :---: | :--- |")
    for row in daily_log:
        lines.append(
            f"| Day {row['day']:02d} | {row['cum_hours']:.2f}h | {row['dive_m']}m | {row['deepest_m']}m | {row['explore_pct']}% "
            f"| `{row['strata_str']}` | {row['relays']}/15 | R{row['rope']}/B{row['bit']} | A{row['armor']}/W{row['blade']} "
            f"| {row['dish']} Lv{row['dish_lv']} | +{row['night_income']} | {row['credits_end']} | {row['repaired']}/3 | {row['events']} |"
        )
    lines.append("")

    if all_failures:
        lines.append("## 失败项明细")
        lines.append("")
        for f in all_failures:
            lines.append(f"- {f}")
        lines.append("")

    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="Abyssal Kitchen v0.32.0 10-hour / 1,000m balance simulator")
    parser.add_argument(
        "--report",
        default="docs/balance/v27_simulation_report.md",
        help="Path to write Markdown report",
    )
    args = parser.parse_args()

    stratum_rows, elite_rows, midboss_rows, boss_summary, combat_failures = evaluate_combat_matrix()
    dish_rows, dish_failures = evaluate_dish_economy()
    daily_log, final_st, campaign_failures = run_10h_campaign()
    guard_checks = verify_sequence_break_guard(boss_summary, midboss_rows, dish_rows, final_st)
    guard_failures = [g["check"] for g in guard_checks if not g["pass"]]

    all_failures = combat_failures + dish_failures + campaign_failures + guard_failures
    report_md = render_markdown_report(
        stratum_rows, elite_rows, midboss_rows, boss_summary, dish_rows, daily_log, final_st, guard_checks, all_failures
    )

    out_path = Path(args.report)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(report_md, encoding="utf-8")

    total_hours = final_st.total_playtime_min / 60.0
    print(f"Report written to {out_path}")
    print(
        f"World: {WORLD_WIDTH_TILES}x{WORLD_DEPTH_TILES} ({WORLD_WIDTH_M}m x {WORLD_DEPTH_M}m) | "
        f"Relays: {len(final_st.relays_unlocked)}/15 | Dishes: {len(dish_rows)} (+bread)"
    )
    print(
        f"Strata: {len(stratum_rows)} | Elites: {len(elite_rows)} | Mid-Bosses: {len(midboss_rows)} | "
        f"Boss HP: {boss_summary['hp_min']}-{boss_summary['pool_hp']} | "
        f"Boss TTK Lv5/Lv4: {boss_summary['ttk_s']}s/{boss_summary['ttk_lv4_s']}s | "
        f"Boss O2 margin: {boss_summary['o2_margin_s']:+.1f}s"
    )
    print(f"Stratum exit % (S1..S4): {final_st.stratum_exit_pct} | Final %: {[final_st.stratum_pct(i) for i in range(1, 6)]}")
    print(
        f"10-Hour Campaign Clear: Day {final_st.clear_day} ({total_hours:.2f}h, "
        f"{final_st.total_playtime_min / max(1, final_st.clear_day):.2f} min/day) | "
        f"deepest={final_st.deepest_m}m rope=Lv{final_st.gear['rope']} bit=Lv{final_st.bit} "
        f"armor=Lv{final_st.gear['armor']} blade=Lv{final_st.gear['blade']} "
        f"repaired={final_st.repaired}/3 boss_dead={final_st.boss_dead} fuel={final_st.fuel}"
    )
    print(f"Story quests completed ({len(final_st.story_quests)}/{len(STORY_ORDER)}): {final_st.story_quests}")
    print(f"Mid-Bosses defeated ({len(final_st.midbosses_defeated)}/4): {final_st.midbosses_defeated}")
    print(f"Special Diner Nights: {final_st.special_nights_seen}")
    print(f"Comics triggered ({len(final_st.comics_seen)}): {final_st.comics_seen}")
    if all_failures:
        print("FAILURES:")
        for item in all_failures:
            print("  -", item)
        return 1
    print("ALL BALANCE INVARIANTS PASSED.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

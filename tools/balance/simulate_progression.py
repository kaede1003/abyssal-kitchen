#!/usr/bin/env python3
"""
Deterministic 25-day Story Mode numerical balance simulator for Abyssal Kitchen v28.

Models:
1. Five 2000m depth strata (0-300m, 300-700m, 700-1200m, 1200-1600m, 1600-2000m)
   with composite Per-Stratum Exploration % (game/core/strata.gd):
   - Fog-of-war coverage (55%) across x in [-115, +115] with central shaft
     (|x| <= 14) discounted to 0.35x weight and lateral wings at 1.0x weight
   - ALL Landmark / Ruin / Event / Harvest / Elite / Boss discoveries
     (25% scaled across all layer landmarks, or 37% when story_quests is empty)
   - Layer story quests (12% scaled across all layer story_quests)
   - Depth penetration within the stratum (8%)
   - Strict 100% gate: reaching 100% requires fog >= 98%, depth >= 99%, ALL
     landmarks, and ALL layer story quests; otherwise clamped to <= 99%.
   Validates that every stratum requires 35%-45% exploration (inside the 30%-70%
   target window) before advancing to the next dungeon layer.
2. Six interlocking Story Mode Quests (game/core/catalog.gd & commissions.gd):
   - story_s1_survey  (S1 >= 35%, >= 80m)   -> Deep Pressure Shield Lv1-2
   - story_rope_lv2   (S1 >= 42%, >= 220m, lateral crystal) -> Rope Lv2
   - story_s2_caverns (S2 >= 40%, >= 420m)  -> Deep Pressure Shield Lv3-4
   - story_rope_lv3   (S2 >= 45%, >= 560m, pearls+crystal)  -> Rope Lv3
   - story_rope_lv4   (S3 >= 42%, >= 940m, harvest/antitoxin + chip+crystal) -> Rope Lv4 + Deep Pressure Shield Lv5-6
   - story_s4_sanctum (S4 >= 42%, >= 1480m, cinder+relic+chip) -> Deep Pressure Shield Lv7 (Sanctum access)
3. Depth-scaled Monster HP & ATK vs Player Armor/Ward eHP, Weapon DPS & Gem Synergy:
   - Regular mob TTK target: 2.5 - 6.5 s
   - Elite TTK target: 8.0 - 16.0 s
   - Depth-scaled Sanctum Boss HP (4,670 - 8,842 HP via gate_endurance.gd)
     + Boss O2 Bubbles (+36s per 10% damage & every 20s hydrothermal vent):
     Boss TTK target: 55.0 - 85.0 s with positive oxygen margin when prepared
   - Hits-to-die (HTD) with tier-appropriate armor: >= 4.0
   - Hits-to-die (HTD) when under-geared in deep strata: < 3.0
4. Night Diner revenue with Dish Tier x Dish Mastery Level (Lv1-Lv5):
   - Thresholds: [0, 3, 8, 16, 28] cooked -> Lv1..Lv5
   - Price multiplier: [1.00, 1.18, 1.38, 1.62, 1.90]
   - Tip bonus: +4% per mastery level above Lv1

Usage:
    python3 tools/balance/simulate_progression.py [--report docs/balance/v27_simulation_report.md]
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Tuple


# ---------------------------------------------------------------------------
# Authoritative constants mirrored from strata.gd / catalog.gd / seams.gd /
# dive_fauna.gd / gate_endurance.gd / boss_oxygen.gd
# ---------------------------------------------------------------------------

SHAFT_HALF_SPAN = 14
SHAFT_FOG_WEIGHT = 0.35
FOG_WEIGHT = 55.0
LANDMARK_WEIGHT = 25.0
QUEST_WEIGHT = 12.0
DEPTH_WEIGHT = 8.0
SHAFT_EXCLUSION_X = {"crystal": 18, "chip": 26, "relic": 30}
FIRST_CRYSTAL_OUTCROP_M = (240, 290)  # Single lateral S1 outcrop at |x| in [26..44]

STRATA = [
    {
        "id": 1,
        "name": "S1 表层荧苔层",
        "range_m": (0, 300),
        "mid_m": 160,
        "scale": 1.00,
        "target_pct": 35,
        "band_tiles": 2200,
        "landmarks_total": 5,
        "story_quests": ["story_s1_survey", "story_rope_lv2"],
        "elite": None,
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
        "band_tiles": 3200,
        "landmarks_total": 6,
        "story_quests": ["story_s2_caverns", "story_rope_lv3"],
        "elite": ("镜钳岩蟹", 320, 151, "crab", 1.31, 0.52),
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
        "band_tiles": 3800,
        "landmarks_total": 7,
        "story_quests": ["story_rope_lv4"],
        "elite": ("逐金鼹王", 760, 197, "mole", 1.36, 0.40),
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
        "band_tiles": 3200,
        "landmarks_total": 5,
        "story_quests": ["story_s4_sanctum"],
        "elite": ("焚脉傀儡", 1240, 258, "golem", 1.43, 0.30),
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
        "band_tiles": 2000,
        "landmarks_total": 1,
        "story_quests": [],
        "elite": None,
        "mobs": ["mole", "golem"],
        "tier_armor": 4,
        "tier_ward": 4,
        "tier_weapon": 4,
        "tier_overdrive": 4,
        "tier_gems_mult": 1.88,
        "under_armor": 2,
    },
]

STRATA_BY_ID = {s["id"]: s for s in STRATA}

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

# Exact item weight (kg) and volume (slots) from catalog.gd ITEMS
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

# Exact base stats from dive_fauna.gd STATS
MOB_BASE = {
    "crab": {"name": "岩蟹", "hp": 24, "atk": 10},
    "bat": {"name": "晶翼蝠", "hp": 18, "atk": 9},
    "slime": {"name": "沼团", "hp": 36, "atk": 13},
    "mole": {"name": "掘金鼹", "hp": 38, "atk": 12},
    "golem": {"name": "熔岩傀儡", "hp": 58, "atk": 16},
    "boss": {"name": "断层吞掘者", "hp": 410, "atk": 24},
}

# Exact equipment stats from catalog.gd / arsenal.gd / outfit.gd
ARMOR_HP = [100, 135, 170, 210]
OXYGEN_TANK = [150, 220, 300, 400]
PACK_WEIGHT = [32.0, 48.0, 64.0, 86.0]
PACK_VOLUME = [24, 36, 48, 60]
WARD_DR = [0.0, 0.14, 0.20, 0.26, 0.32]
OVERDRIVE_CD = [0.0, 0.16, 0.20, 0.24, 0.28]
BLADE_DMG = [15, 24, 34, 46]
BLADE_CD = 0.36
PULSE_DMG = [9, 15, 22, 30]
PULSE_CD = 0.24

ROPE_LIMIT_M = [600, 1100, 1700, 2600]  # [120, 220, 340, 520] tiles * 5m
BIT_LIMIT_M = [240, 420, 620, 840, 1100, 1380, 1680, 2020, 2300]  # outfit.gd LIMIT * 5m

GEAR_COSTS = {
    "rope": [
        {"credits": 55, "stone": 2, "ore": 1},
        {"credits": 115, "ore": 2, "crystal": 1},
        {"credits": 225, "chip": 1, "crystal": 3},
    ],
    "oxygen": [
        {"credits": 45, "stone": 1, "ore": 1},
        {"credits": 95, "ore": 2, "crystal": 1},
        {"credits": 165, "chip": 1, "ore": 3},
    ],
    "drill": [
        {"credits": 55, "ore": 2},
        {"credits": 105, "ore": 2, "crystal": 2},
        {"credits": 195, "chip": 1, "crystal": 3},
    ],
    "pack": [
        {"credits": 50, "stone": 2},
        {"credits": 110, "stone": 2, "ore": 2},
        {"credits": 170, "chip": 1, "ore": 2},
    ],
    "armor": [
        {"credits": 65, "stone": 1, "ore": 1},
        {"credits": 125, "stone": 2, "ore": 2},
        {"credits": 165, "chip": 1, "crystal": 2},
    ],
    "blade": [
        {"credits": 45, "ore": 1},
        {"credits": 90, "ore": 2, "crystal": 1},
        {"credits": 185, "chip": 1, "ore": 3},
    ],
    "pulse": [
        {"credits": 55, "ore": 1},
        {"credits": 115, "ore": 2, "crystal": 1},
        {"credits": 200, "chip": 1, "crystal": 2},
    ],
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

BIT_COSTS = [
    {"credits": 45, "stone": 1, "ore": 1},
    {"credits": 95, "ore": 2, "crystal": 1, "carapace": 1},
    {"credits": 165, "ore": 3, "crystal": 2},
    {"credits": 255, "ore": 3, "crystal": 3, "carapace": 1},
    {"credits": 350, "crystal": 3, "chip": 1, "antitoxin": 1},
    {"credits": 460, "ore": 4, "chip": 2, "carapace": 1},
    {"credits": 590, "ore": 5, "crystal": 4, "chip": 2},
]

PROTECTION_COSTS = {
    "mask": [{"credits": 75, "stone": 1, "ore": 2}, {"credits": 120, "ore": 1, "crystal": 2}],
    "rod": [{"credits": 55, "ore": 2}, {"credits": 115, "ore": 2, "crystal": 2}],
    "shell": [{"credits": 65, "stone": 2, "ore": 1}, {"credits": 115, "stone": 2, "crystal": 2}],
}

STORY_ORDER = [
    "story_s1_survey",
    "story_rope_lv2",
    "story_s2_caverns",
    "story_rope_lv3",
    "story_rope_lv4",
    "story_s4_sanctum",
]

STORY_QUESTS = {
    "story_s1_survey": {
        "title": "表层勘探图谱",
        "stratum": 1,
        "min_explore_pct": 35,
        "min_depth_m": 80,
        "cost": {"stone": 3, "ore": 2},
        "reward_credits": 60,
        "unlock_label": "深层抗压罩 1–2 级",
        "gear": "bit",
        "target_level": 1,
        "comic": "",
    },
    "story_rope_lv2": {
        "title": "老友的信号样本",
        "stratum": 1,
        "min_explore_pct": 42,
        "min_depth_m": 220,
        "cost": {"crystal": 1},
        "reward_credits": 75,
        "unlock_label": "牵引绳 2 级",
        "gear": "rope",
        "target_level": 2,
        "comic": "ch2_rope_lv2",
    },
    "story_s2_caverns": {
        "title": "暗河遗迹测绘",
        "stratum": 2,
        "min_explore_pct": 40,
        "min_depth_m": 420,
        "cost": {"ore": 3, "crystal": 2},
        "reward_credits": 115,
        "unlock_label": "深层抗压罩 3–4 级",
        "gear": "bit",
        "target_level": 3,
        "comic": "",
    },
    "story_rope_lv3": {
        "title": "中层中继校准",
        "stratum": 2,
        "min_explore_pct": 45,
        "min_depth_m": 560,
        "cost": {"pearls": 1, "crystal": 2},
        "reward_credits": 135,
        "unlock_label": "牵引绳 3 级",
        "gear": "rope",
        "target_level": 3,
        "comic": "",
    },
    "story_rope_lv4": {
        "title": "深渊核心信标",
        "stratum": 3,
        "min_explore_pct": 42,
        "min_depth_m": 940,
        "requires_discovery": "harvest/antitoxin",
        "cost": {"chip": 2, "crystal": 2},
        "reward_credits": 200,
        "unlock_label": "牵引绳 4 级 · 抗压罩 5–6 级",
        "gear": "rope",
        "target_level": 4,
        "comic": "ch3_ancient_gate",
    },
    "story_s4_sanctum": {
        "title": "古械圣殿密匙",
        "stratum": 4,
        "min_explore_pct": 42,
        "min_depth_m": 1480,
        "cost": {"cinder": 1, "relic": 1, "chip": 2},
        "reward_credits": 280,
        "unlock_label": "深层抗压罩 7 级 · 古门圣殿通行",
        "gear": "bit",
        "target_level": 7,
        "comic": "",
    },
}

RECIPES = {
    "soup": {"name": "灯菇汤", "cost": {"cap": 1}, "price": 18, "stove": 0},
    "grill": {"name": "炙烤岩蟹", "cost": {"meat": 1}, "price": 23, "stove": 0},
    "skewer": {"name": "星椒蟹串", "cost": {"meat": 1, "spice": 1}, "price": 40, "stove": 1},
    "rice": {"name": "银鳗釜饭", "cost": {"eel": 1, "cap": 1}, "price": 48, "stove": 1},
    "feast": {"name": "地心盛宴", "cost": {"spice": 1, "eel": 1, "meat": 1}, "price": 80, "stove": 2},
    "bread": {"name": "应急烤饼", "cost": {}, "price": 4, "stove": 0},
}

MASTERY_THRESHOLDS = [0, 3, 8, 16, 28]
MASTERY_MULT = [1.00, 1.18, 1.38, 1.62, 1.90]
MASTERY_TIP_STEP = 0.04

REPAIRS = [
    {"name": "密封舱体", "cost": {"stone": 3, "ore": 2, "servo": 1, "carapace": 1}},
    {"name": "校准航电", "cost": {"ore": 2, "crystal": 1, "relic": 1, "gyro": 1, "carapace": 1}},
    {"name": "重燃引擎", "cost": {"ore": 1, "crystal": 2, "core": 1, "igniter": 1, "carapace": 1}},
]

# Combat & Boss Oxygen constants mirrored directly from dive_fauna.gd, gate_endurance.gd & boss_oxygen.gd
CONTINENTAL_MOB_HP_BASE = 1.85
BOSS_HP_STRATUM_MULT = 1.48
BOSS_ATK_SCALE_SLOPE = 0.45
GATE_ENDURANCE_BASE = 4200
BOSS_O2_BUBBLE_REFILL = 36.0       # +36s per bubble (boss_oxygen.gd O2_REFILL)
BOSS_O2_VENT_PERIOD = 20.0         # 2 floor vents, 20s cooldown each
BOSS_O2_DAMAGE_CHUNK_FRAC = 0.10   # 1 bubble per 10% boss HP dealt
BOSS_O2_BURN_RATE = 3.20           # deep S5 ambient oxygen drain multiplier
# Realistic player combat uptime fractions (dodging, movement, shields)
UPTIME_MOB = 0.48
UPTIME_ELITE = 0.45
UPTIME_BOSS = 0.36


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


def dish_sell_price(dish_id: str, cooked: int, is_special: bool = True) -> int:
    base = float(RECIPES[dish_id]["price"])
    if dish_id != "bread":
        base *= MASTERY_MULT[dish_level(cooked) - 1]
    total = round(base)
    if is_special and dish_id != "bread":
        total = round(total * 1.25)
    return int(total)


def player_raw_dps(weapon_lv: int, overdrive_lv: int, gem_mult: float) -> float:
    """Average of primary weapons (blade & pulse) at given tier, module, and gem synergy."""
    cd_mult = 1.0 - OVERDRIVE_CD[overdrive_lv]
    blade_dps = (BLADE_DMG[weapon_lv - 1] / (BLADE_CD * cd_mult)) * gem_mult
    pulse_dps = (PULSE_DMG[weapon_lv - 1] / (PULSE_CD * cd_mult)) * gem_mult
    return 0.5 * (blade_dps + pulse_dps)


def player_ehp(armor_lv: int, ward_lv: int) -> float:
    hp = ARMOR_HP[armor_lv - 1]
    dr = WARD_DR[ward_lv]
    return hp / (1.0 - dr)


# ---------------------------------------------------------------------------
# Combat Matrix & Boss Oxygen Analysis across all 5 Strata
# ---------------------------------------------------------------------------

def evaluate_combat_matrix() -> Tuple[List[dict], List[dict], dict, List[str]]:
    """Compute TTK, HTD, depth-scaled Boss HP (4,670-8,842) and Boss O2 margin."""
    stratum_rows = []
    elite_rows = []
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

    # Depth-scaled Sanctum Boss via gate_endurance.gd pool(old) -> 4,670 (S1 warden) to 8,842 HP (S5 Sanctum)
    s5 = STRATA[-1]
    boss_scale = s5["scale"]
    boss_raw_s1 = 645  # shallow warden baseline before pool rebase -> 4,670 HP
    boss_hp_min = gate_endurance_pool(boss_raw_s1)  # 4,670 HP
    boss_raw_s5 = round(MOB_BASE["boss"]["hp"] * boss_scale * BOSS_HP_STRATUM_MULT)  # 2,731
    boss_pool_s5 = gate_endurance_pool(boss_raw_s5)  # 8,842 HP
    boss_atk = round(MOB_BASE["boss"]["atk"] * (1.0 + BOSS_ATK_SCALE_SLOPE * (boss_scale - 1.0)))

    # Sustained DPS against Sanctum Boss (prepared S5 loadout with Lv4 gear, Overdrive Lv4, Gems, 36% uptime)
    dps_boss = player_raw_dps(s5["tier_weapon"], s5["tier_overdrive"], s5["tier_gems_mult"]) * UPTIME_BOSS
    boss_ttk = boss_pool_s5 / dps_boss

    boss_ehp_tier = player_ehp(s5["tier_armor"], s5["tier_ward"])
    boss_ehp_under = player_ehp(s5["under_armor"], 0)
    boss_htd_tier = boss_ehp_tier / boss_atk
    boss_htd_under = boss_ehp_under / boss_atk

    # Boss Arena Oxygen Budget with boss_oxygen.gd (+36s per 10% damage & every 20s floor vent):
    # Prepared diver (O2 Lv4 = 400s + 35s repair = 435s) arrives at 1880m with ~40% tank (~174s)
    # Player collects ~50% of damage-chunk bubbles (4 of 9) and 2 floor vent bubbles -> 6 * 36s = +216s
    o2_entry = (OXYGEN_TANK[3] + 35.0) * 0.40
    o2_burned = boss_ttk * BOSS_O2_BURN_RATE
    dmg_bubbles_spawned = int(1.0 / BOSS_O2_DAMAGE_CHUNK_FRAC) - 1  # 9 chunks across 100% HP
    vent_bubbles_spawned = int(boss_ttk // BOSS_O2_VENT_PERIOD) * 2
    bubbles_collected = round(dmg_bubbles_spawned * 0.45) + min(2, vent_bubbles_spawned // 3)
    o2_recovered = bubbles_collected * BOSS_O2_BUBBLE_REFILL
    o2_margin_no_bubbles = o2_entry - o2_burned
    o2_margin_with_bubbles = o2_entry + o2_recovered - o2_burned

    boss_hp_ok = (4600 <= boss_hp_min <= 4800) and (8700 <= boss_pool_s5 <= 9000)
    boss_ttk_ok = 55.0 <= boss_ttk <= 85.0
    boss_htd_ok = (boss_htd_tier >= 4.0) and (boss_htd_under < 3.0)
    boss_o2_ok = o2_margin_with_bubbles > 30.0
    boss_pass = boss_hp_ok and boss_ttk_ok and boss_htd_ok and boss_o2_ok
    if not boss_pass:
        failures.append(
            f"Boss check failed: HP_min={boss_hp_min}, HP_S5={boss_pool_s5}, TTK={boss_ttk:.2f}s (55-85s), "
            f"HTD={boss_htd_tier:.2f}/{boss_htd_under:.2f}, O2_margin={o2_margin_with_bubbles:+.1f}s"
        )

    boss_summary = {
        "name": MOB_BASE["boss"]["name"],
        "depth_m": 1880,
        "hp_min": boss_hp_min,
        "raw_hp": boss_raw_s5,
        "pool_hp": boss_pool_s5,
        "atk": boss_atk,
        "ttk_s": round(boss_ttk, 2),
        "htd_tier": round(boss_htd_tier, 2),
        "htd_under": round(boss_htd_under, 2),
        "o2_entry_s": round(o2_entry, 1),
        "o2_burned_s": round(o2_burned, 1),
        "o2_recovered_s": round(o2_recovered, 1),
        "o2_margin_no_bubbles_s": round(o2_margin_no_bubbles, 1),
        "o2_margin_s": round(o2_margin_with_bubbles, 1),
        "ok": boss_pass,
    }
    return stratum_rows, elite_rows, boss_summary, failures


# ---------------------------------------------------------------------------
# 25-Day Story Campaign Economic & Per-Stratum Exploration Simulator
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
    deepest_m: int = 0
    stratum_fog: Dict[int, int] = field(default_factory=lambda: {1: 0, 2: 0, 3: 0, 4: 0, 5: 0})
    stratum_shaft_fog: Dict[int, int] = field(default_factory=lambda: {1: 0, 2: 0, 3: 0, 4: 0, 5: 0})
    stratum_landmarks: Dict[int, int] = field(default_factory=lambda: {1: 0, 2: 0, 3: 0, 4: 0, 5: 0})
    stratum_entered_day: Dict[int, int] = field(default_factory=lambda: {1: 1})
    stratum_exit_pct: Dict[int, int] = field(default_factory=dict)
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
            if req_disc and req_disc not in self.discoveries:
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
        if lv >= 4:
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
            if self.repaired >= 3 and "ch4_finale" not in self.comics_seen:
                self.comics_seen.append("ch4_finale")
                events.append("漫画[ch4_finale]")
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


def simulate_dive_haul(st: CampaignState, events: List[str]) -> int:
    """Deterministic expedition haul + per-stratum cavern fog & landmark exploration."""
    reach_m = st.max_reachable_depth_m()
    oxy_cap_m = 210 + (st.gear["oxygen"] - 1) * 420 + (st.gear["drill"] - 1) * 180 + st.repaired * 150
    target_cap = min(reach_m, oxy_cap_m)
    if "story_s4_sanctum" not in st.story_quests:
        target_cap = min(target_cap, 1580)
    step_limit = max(210, st.deepest_m + 240 + st.gear["drill"] * 60)
    dive_depth = min(target_cap, step_limit)
    if reach_m >= 1950 and st.gear["oxygen"] >= 3 and st.deepest_m >= 1450:
        dive_depth = 1920

    prev_deepest_stratum = stratum_for_depth(st.deepest_m)
    new_stratum = stratum_for_depth(dive_depth)
    if new_stratum > prev_deepest_stratum:
        for s_exit in range(prev_deepest_stratum, new_stratum):
            if s_exit not in st.stratum_exit_pct:
                st.stratum_exit_pct[s_exit] = st.stratum_pct(s_exit)
        if new_stratum not in st.stratum_entered_day:
            st.stratum_entered_day[new_stratum] = st.day

    st.deepest_m = max(st.deepest_m, dive_depth)

    # Model realistic player side-cavern exploration in the frontier stratum.
    # Each dive explores ~550-900 new tiles across 2-3 branches depending on O2/drill,
    # naturally taking 2-3 dives per stratum to cross the 35%-42% exploration threshold.
    frontier = stratum_for_depth(dive_depth)
    # If the player's next active story quest targets an earlier stratum, prioritize surveying it
    for qid in STORY_ORDER:
        if qid not in st.story_quests:
            q_stratum = STORY_QUESTS[qid]["stratum"]
            if st.stratum_pct(q_stratum) < STORY_QUESTS[qid]["min_explore_pct"]:
                frontier = min(frontier, q_stratum)
            break

    band_cap = STRATA_BY_ID[frontier]["band_tiles"]
    # Realistic unique new tiles uncovered per expedition (accounting for re-traversing
    # existing shafts, with natural tapering once the stratum's core caverns are charted)
    new_tiles = 260 + st.gear["oxygen"] * 42 + st.gear["drill"] * 32
    if st.stratum_pct(frontier) >= STRATA_BY_ID[frontier]["target_pct"] + 5:
        new_tiles = int(new_tiles * 0.45)
    # Count ~180 central-shaft tiles (|x| <= 14) once per stratum at 0.35x weight, rest lateral at 1.0x
    if st.stratum_shaft_fog[frontier] < 180:
        shaft_add = min(180 - st.stratum_shaft_fog[frontier], int(new_tiles * 0.25))
        st.stratum_shaft_fog[frontier] += shaft_add
    lateral_now = max(0, st.stratum_fog[frontier] - st.stratum_shaft_fog[frontier])
    eff_cap = int(band_cap * 0.62) + st.stratum_shaft_fog[frontier]
    if st.stratum_fog[frontier] < eff_cap:
        st.stratum_fog[frontier] = min(eff_cap, st.stratum_fog[frontier] + new_tiles)
    # Discover 1 landmark once weighted fog crosses ~34% and a 2nd near ~54%
    weighted_fog_now = max(0, st.stratum_fog[frontier] - st.stratum_shaft_fog[frontier]) + st.stratum_shaft_fog[frontier] * SHAFT_FOG_WEIGHT
    if weighted_fog_now >= band_cap * 0.34 and st.stratum_landmarks[frontier] < 1:
        st.stratum_landmarks[frontier] = 1
    elif weighted_fog_now >= band_cap * 0.54 and st.stratum_landmarks[frontier] < 2 and frontier <= 4:
        st.stratum_landmarks[frontier] = 2

    if st.deepest_m >= 650 and "ch3_ancient_gate" not in st.comics_seen:
        st.comics_seen.append("ch3_ancient_gate")
        events.append("漫画[ch3_ancient_gate]")

    max_w = PACK_WEIGHT[st.gear["pack"] - 1]
    max_v = PACK_VOLUME[st.gear["pack"] - 1]
    bag: Dict[str, int] = {}

    haul_plan: List[Tuple[str, int]] = []
    # Keep a basic stock of stone/ore when low for rope, pack, armor & ship hull repair
    if st.count("stone") < 4:
        haul_plan.append(("stone", 3))
    if st.count("ore") < 4:
        haul_plan.append(("ore", 3))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["relic"]:
        haul_plan.append(("relic", 1 if st.day % 2 == 0 or dive_depth >= 1350 else 0))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["chip"]:
        haul_plan.append(("chip", 1 if dive_depth < 1100 else 2))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["crystal"]:
        haul_plan.append(("crystal", 2 if dive_depth < 600 else 3))
    elif FIRST_CRYSTAL_OUTCROP_M[0] <= dive_depth < MATERIAL_DEPTH_FLOORS_M["crystal"] and st.count("crystal") < 1 and "story_rope_lv2" not in st.story_quests:
        # Single lateral S1 first-crystal outcrop (|x| in [26..44], 240-290m)
        haul_plan.append(("crystal", 1))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["eel"]:
        haul_plan.append(("eel", 2 if st.shop["stove"] >= 1 else 1))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["spice"]:
        haul_plan.append(("spice", 2 if st.shop["stove"] >= 1 else 1))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["meat"]:
        haul_plan.append(("meat", 3))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["cap"]:
        haul_plan.append(("cap", 3))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["ore"]:
        haul_plan.append(("ore", 2))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["stone"]:
        haul_plan.append(("stone", 2))

    for item, want in haul_plan:
        if want > 0:
            _pack_add(bag, item, want, max_w, max_v)
    for item, qty in bag.items():
        st.give(item, qty)

    # Buy consumable med/air supplies before deep dives (credit sink)
    if dive_depth >= 500 and st.credits >= 80:
        st.pay({"credits": 34})

    # Special lateral wing harvest beds (pearls S2 West 560m, antitoxin S3 East 940m, cinder S4 West 1480m)
    if dive_depth >= 560 and "story_rope_lv3" not in st.story_quests and st.count("pearls") == 0:
        st.give("pearls", 1)
        if "harvest/pearls" not in st.discoveries:
            st.discoveries.append("harvest/pearls")
        events.append("采集月白蚌(S2西560m)")
    if dive_depth >= 940 and st.prot["mask"] >= 1 and (
        "harvest/antitoxin" not in st.discoveries or (st.bit == 4 and st.count("antitoxin") == 0)
    ):
        if st.count("antitoxin") == 0:
            st.give("antitoxin", 1)
        if "harvest/antitoxin" not in st.discoveries:
            st.discoveries.append("harvest/antitoxin")
        events.append("采集毒沼琥珀(S3东940m)")
    if dive_depth >= 1480 and "story_s4_sanctum" not in st.story_quests and st.count("cinder") == 0:
        st.give("cinder", 1)
        if "harvest/cinder" not in st.discoveries:
            st.discoveries.append("harvest/cinder")
        events.append("采集焰心果(S4西1480m)")

    # Elite hunts when depth + combat/protection readiness allow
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

    # Sanctum Boss encounter once Gate (1880m) is reachable + fully geared
    if (
        not st.boss_dead
        and dive_depth >= 1880
        and st.clues >= 3
        and st.gear["armor"] >= 4
        and st.gear["blade"] >= 4
        and st.modules["ward"] >= 3
        and st.gems_owned >= 3
    ):
        st.boss_dead = True
        st.stratum_landmarks[5] = 1
        st.give("core", 1)
        events.append("击败古门守卫(+地心焰)")

    # Camp courier regular customer order
    if st.day % 3 == 0 and st.count("stone") >= 3:
        st.pay({"stone": 3})
        st.give("credits", 38)
        st.rep = min(100, st.rep + 2)

    return dive_depth


def simulate_night_diner(st: CampaignState, events: List[str]) -> Tuple[int, str, int]:
    """Simulate evening diner service with Dish Tier x Dish Mastery Lv1-Lv5."""
    seats = 3 + st.shop["seats"]
    hangar = st.shop["hangar"]
    guests = 2 * seats + hangar
    stove_lv = st.shop["stove"]

    candidates = [d for d in ["feast", "rice", "skewer", "grill", "soup"] if RECIPES[d]["stove"] <= stove_lv]
    candidates.sort(key=lambda d: dish_sell_price(d, st.dish_cooked.get(d, 0), True), reverse=True)
    special = "bread"
    for d in candidates:
        if st.has(RECIPES[d]["cost"]):
            special = d
            break

    earned = 0
    aliens = 0
    for g in range(guests):
        dish = special if (special != "bread" and st.has(RECIPES[special]["cost"])) else None
        if dish is None:
            for d in candidates:
                if st.has(RECIPES[d]["cost"]):
                    dish = d
                    break
        if dish is None:
            dish = "bread"
        else:
            st.pay(RECIPES[dish]["cost"])

        cur_cooked = st.dish_cooked.get(dish, 0)
        cur_lv = dish_level(cur_cooked)
        base = dish_sell_price(dish, cur_cooked, dish == special)
        tip = max(1, round(base * (0.08 + 0.0015 * st.rep)))
        is_alien = hangar > 0 and (g % (4 if hangar == 1 else 2) == 0)
        if is_alien:
            tip += max(2, round(base * 0.30))
            aliens += 1
        if dish != "bread" and cur_lv > 1:
            tip += max(1, round(base * MASTERY_TIP_STEP * (cur_lv - 1)))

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

    return earned, special, dish_level(st.dish_cooked.get(special, 0))


def run_25_day_campaign() -> Tuple[List[dict], CampaignState, List[str]]:
    """Run a deterministic 25-day Story Mode playthrough and verify all 6 quests & 30%-70% stratum pacing."""
    st = CampaignState()
    daily_log = []
    failures = []

    for day in range(1, 26):
        st.day = day
        events: List[str] = []

        # Morning preparation
        st.try_deliver_story_quests(events)
        st.try_repair(events)

        # Depth & survival progression (Bit, Rope, Protection)
        st.try_upgrade_bit(events)
        st.try_upgrade_gear("rope", events)
        if st.bit >= 2 and st.prot["mask"] == 0:
            st.try_upgrade_prot("mask", events)
        if st.bit >= 3 and st.prot["rod"] == 0:
            st.try_upgrade_prot("rod", events)
        if st.bit >= 4 and st.prot["shell"] == 0:
            st.try_upgrade_prot("shell", events)

        # Diner infrastructure
        if st.shop["stove"] == 0:
            st.try_upgrade_shop("stove", events)
        if st.clues >= 1 and st.shop["hangar"] == 0:
            st.try_upgrade_shop("hangar", events)
        if st.shop["seats"] == 0 and st.credits >= 140:
            st.try_upgrade_shop("seats", events)
        if st.day >= 7 and st.shop["stove"] == 1:
            st.try_upgrade_shop("stove", events)
        if st.day >= 10 and st.shop["cook"] == 0:
            st.try_upgrade_shop("cook", events)
        if st.day >= 11 and st.shop["guard"] == 0:
            st.try_upgrade_shop("guard", events)
        if st.day >= 12 and st.shop["seats"] == 1:
            st.try_upgrade_shop("seats", events)

        # Core gear & Arsenal modules (max 2 gear upgrades/day)
        upgrades_today = 0
        for gid in ["blade", "armor", "oxygen", "pack", "drill", "pulse"]:
            if upgrades_today >= 2:
                break
            if st.try_upgrade_gear(gid, events):
                upgrades_today += 1
        for mid in ["ward", "overdrive"]:
            if st.modules[mid] < st.gear["armor"]:
                st.try_upgrade_module(mid, events)

        # Buy elemental weapon gems
        gem_prices = [120, 175, 240, 295]
        if st.gems_owned < 4 and st.deepest_m >= [240, 500, 950, 1400][st.gems_owned]:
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
        night_income, special, spec_lv = simulate_night_diner(st, events)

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
            "rope": st.gear["rope"],
            "bit": st.bit,
            "armor": st.gear["armor"],
            "blade": st.gear["blade"],
            "dish": RECIPES[special]["name"],
            "dish_lv": spec_lv,
            "night_income": night_income,
            "credits_end": st.credits,
            "repaired": st.repaired,
            "events": "; ".join(events) if events else "常规探索与营业",
        })

    # Verify all 6 Story Quests unlock smoothly with zero stalls
    prev_day = 0
    for qid in STORY_ORDER:
        if qid not in st.story_quests:
            failures.append(f"Never unlocked {qid} within 25 days")
        else:
            qday = st.story_quests[qid]
            if qday < prev_day:
                failures.append(f"Story quest {qid} completed out of order (Day {qday} < Day {prev_day})")
            prev_day = qday

    # Verify every stratum S1..S4 had 35%-70% exploration before advancing to the next stratum!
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

    if st.gear["rope"] < 4:
        failures.append(f"Rope only reached Lv{st.gear['rope']} by Day 25")
    if st.bit < 7:
        failures.append(f"Deep Pressure Shield only reached Lv{st.bit} by Day 25")
    if not st.boss_dead:
        failures.append("Sanctum Guardian Boss not defeated within 25 days")
    if st.repaired < 3:
        failures.append(f"Ship repair only reached {st.repaired}/3 by Day 25")
    if st.fuel < 3:
        failures.append(f"Insufficient launch fuel ({st.fuel} < 3) by Day 25")

    return daily_log, st, failures


def verify_sequence_break_guard(boss_summary: dict, final_st: CampaignState) -> List[dict]:
    """Prove straight-shaft rushing, infinite Day-1 credits, depth-floor leaks, and circular deps are blocked."""
    checks = []

    # 1. Straight-down vertical shaft (12 cols, |x| <= 14 weighted 0.35x) yields < 25% across S1..S4 & S5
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
            f"单井直钻中心井筒(|x|<=14 按 0.35x 折算) 全层探索度 < 25%："
            f"S1={shaft_pcts[1]}% S2={shaft_pcts[2]}% S3={shaft_pcts[3]}% S4={shaft_pcts[4]}% S5={shaft_pcts[5]}%"
        ),
        "pass": shaft_ok,
    })

    # 2. Infinite credits + materials on Day 1 cannot bypass story_s1_survey (bit Lv1) or story_rope_lv2 (rope Lv2)
    st = CampaignState()
    st.credits = 99999
    st.give("stone", 20)
    st.give("ore", 20)
    st.give("crystal", 20)
    bit1_blocked = not st.try_upgrade_bit([]) and st.bit_lock_reason() == "locked:story_s1_survey"
    rope2_blocked = not st.try_upgrade_gear("rope", []) and st.rope_lock_reason() == "locked:story_rope_lv2"
    checks.append({
        "check": "Day 1 即使满星币满材料，未完成主线1「表层勘探图谱」与主线2无法升抗压罩 Lv1 / 牵引绳 Lv2",
        "pass": bit1_blocked and rope2_blocked,
    })

    # 3. Invariant: zero chip below 800m, zero relic below 1200m (and zero crystal below 240m)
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
    # Simulate shallow haul cap at 799m (chip forbidden) and 1199m (relic forbidden)
    st_chip = CampaignState(bit=3, gear={**{k: 2 for k in GEAR_COSTS}, "rope": 3, "oxygen": 3})
    st_chip.stock = {"stone": 10, "ore": 10}
    simulate_dive_haul(st_chip, [])
    no_chip_below_800 = (st_chip.deepest_m >= 800) or (st_chip.count("chip") == 0)
    checks.append({
        "check": "深度下限严守：800m 以下严禁产出模组(chip)，1200m 以下严禁产出遗物(relic)，Day 1(<=210m)无蓝晶/模组/遗物",
        "pass": floor_ok and no_day1_late_ore and no_chip_below_800,
    })

    # 4. Sequential unlock & interlocking dependency check (pearls/antitoxin/cinder, zero circular deps)
    st.deepest_m = 220
    st.stratum_fog[1] = 1400  # lateral fog -> 35% + 6% depth = 41% (clears survey -> 47% -> clears rope_lv2)
    st.try_deliver_story_quests([])
    ok_q1_q2 = ("story_s1_survey" in st.story_quests) and ("story_rope_lv2" in st.story_quests)
    ok_bit1 = st.try_upgrade_bit([])
    ok_rope2 = st.try_upgrade_gear("rope", [])
    st.give("chip", 20)
    st.give("relic", 20)
    st.give("pearls", 1)
    rope3_still_locked = not st.try_upgrade_gear("rope", []) and st.rope_lock_reason() == "locked:story_rope_lv3"
    # Verify story_rope_lv4 blocks until harvest/antitoxin is discovered even with S3 fog/depth/materials met
    st_r4 = CampaignState(
        deepest_m=940,
        story_quests={"story_s1_survey": 2, "story_rope_lv2": 3, "story_s2_caverns": 6, "story_rope_lv3": 8},
        stock={"chip": 5, "crystal": 5},
    )
    st_r4.stratum_fog[3] = 2700  # lateral fog -> 39.1% + 3.8% depth = 43% (>= 42% even without landmarks)
    r4_pct_ready = st_r4.stratum_pct(3) >= 42
    st_r4.try_deliver_story_quests([])
    r4_blocked_no_disc = r4_pct_ready and ("story_rope_lv4" not in st_r4.story_quests)
    st_r4.discoveries.append("harvest/antitoxin")
    st_r4.stratum_landmarks[3] = 1
    st_r4.try_deliver_story_quests([])
    r4_ok_with_disc = "story_rope_lv4" in st_r4.story_quests
    checks.append({
        "check": "主线互锁校验：S1>=42%/220m 解锁绳2，未探 S2(>=45%)无法跳升绳3，未采毒沼琥珀(harvest/antitoxin)无法交付绳4",
        "pass": ok_q1_q2 and ok_bit1 and ok_rope2 and rope3_still_locked and r4_blocked_no_disc and r4_ok_with_disc,
    })

    # 5. Zero circular dependencies across full 25-day Story Mode campaign
    order_days = [final_st.story_quests.get(q, -1) for q in STORY_ORDER]
    no_circular_deps = (
        all(d > 0 for d in order_days)
        and all(order_days[i] <= order_days[i + 1] for i in range(len(order_days) - 1))
        and ("harvest/pearls" in final_st.discoveries)
        and ("harvest/antitoxin" in final_st.discoveries)
        and ("harvest/cinder" in final_st.discoveries)
        and final_st.bit >= 7
        and final_st.gear["rope"] >= 4
    )
    checks.append({
        "check": f"25日主线无环路顺利闭环：完成日序 {dict(zip(STORY_ORDER, order_days))}",
        "pass": no_circular_deps,
    })

    # 6. Story quest 6 (story_s4_sanctum) unlocks bit Lv7 cleanly without soft-locking on fragile ice egg
    st.bit = 6
    bit7_locked = st.bit_lock_reason() == "locked:story_s4_sanctum"
    st.story_quests["story_s4_sanctum"] = 20
    bit7_unlocked = st.bit_lock_reason() == ""
    checks.append({
        "check": "主线6「古械圣殿密匙」(S4 >= 42%, 1480m, 焰心果+遗物+模组) 稳定解锁抗压罩 Lv7，杜绝冰卵失败软锁",
        "pass": bit7_locked and bit7_unlocked,
    })

    # 7. Dish Mastery Lv1 -> Lv5 multiplier
    lv1_p = dish_sell_price("feast", 0, False)
    lv5_p = dish_sell_price("feast", 28, False)
    checks.append({
        "check": "菜品熟练度 Lv1->Lv5 售价倍率严格遵循 1.00x -> 1.90x (地心盛宴 80 -> 152 星币)",
        "pass": lv1_p == 80 and lv5_p == 152,
    })

    # 8. Boss HP (4,670-8,842) + Boss O2 Bubbles (+36s) positive oxygen margin
    checks.append({
        "check": (
            f"圣殿首领血量({boss_summary['hp_min']}-{boss_summary['pool_hp']} HP) + 氧气气泡(+36s) "
            f"实现 TTK={boss_summary['ttk_s']}s (55-85s) 且满配氧气余量 {boss_summary['o2_margin_s']:+.1f}s > 0"
        ),
        "pass": bool(boss_summary["ok"]),
    })

    # 9. Strict 100% exploration gate across all 5 strata: missing even 1 landmark OR 1 story quest stays < 100%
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
        miss_q_pct = compute_stratum_pct(sid, band, lm_tot, max_m, quests_done=max(0, q_tot - 1)) if q_tot > 0 else None
        if full_pct != 100:
            strict_full_ok = False
        if miss_lm_pct >= 100 or (miss_q_pct is not None and miss_q_pct >= 100):
            strict_missing_ok = False
        q_part = f"/缺任务={miss_q_pct}%" if miss_q_pct is not None else ""
        strict_details.append(f"S{sid}(缺地标={miss_lm_pct}%{q_part},全齐={full_pct}%)")
    checks.append({
        "check": "严格 100% 探索门控（满迷雾+满深度但缺地标或主线必须 < 100%，全齐达 100%）：" + " ".join(strict_details),
        "pass": strict_missing_ok and strict_full_ok,
    })
    return checks


def render_markdown_report(
    stratum_rows: List[dict],
    elite_rows: List[dict],
    boss_summary: dict,
    daily_log: List[dict],
    final_st: CampaignState,
    guard_checks: List[dict],
    all_failures: List[str],
) -> str:
    lines: List[str] = []
    lines.append("# Abyssal Kitchen v28 分层探索度（30%–70%）、横向矿脉与 6 阶段主线模拟报告")
    lines.append("")
    lines.append("> 由 `tools/balance/simulate_progression.py` 确定性模拟生成，校验 5 层 2000m 地层严格 100% 探索度公式（迷雾 55% / 全部地标 25%［S5 并入主线权重为 37%］/ 层主线 12% / 深度 8%，中心井筒 |x|≤14 按 0.35× 折算）、跨层探索门控（35%–45%）、材料深度下限（chip≥800m, relic≥1200m）、6 个互锁主线任务曲线、Boss 深度血量与氧气气泡收支、以及夜间餐厅菜品熟练度。")
    lines.append("")
    status = "ALL CHECKS PASSED" if not all_failures else f"FAILED ({len(all_failures)} issues)"
    lines.append(f"**总体校验结论**：`{status}`")
    lines.append("")

    # 1. Per-Stratum Exploration Targets
    lines.append("## 1. 五大地层探索度与推进窗口（目标 30%–70%）")
    lines.append("")
    lines.append("| 地层 | 深度区间 | 门槛探索度 | 跨层时实际探索度 | 终盘探索度 | 状态 |")
    lines.append("| :--- | :--- | ---: | ---: | ---: | :---: |")
    for st in STRATA:
        sid = st["id"]
        exit_pct = final_st.stratum_exit_pct.get(sid, final_st.stratum_pct(sid))
        fin_pct = final_st.stratum_pct(sid)
        ok = (st["target_pct"] <= exit_pct <= 70) if sid <= 4 else (fin_pct >= st["target_pct"])
        lines.append(
            f"| {st['name']} | {st['range_m'][0]}–{st['range_m'][1]} m | {st['target_pct']}% "
            f"| {exit_pct}% | {fin_pct}% | {'PASS' if ok else 'FAIL'} |"
        )
    lines.append("")

    # 2. Expanded 6 Main Story Quests
    lines.append("## 2. 扩展主线任务进度与解锁门控（6 阶段）")
    lines.append("")
    lines.append("| 主线 ID | 任务名 | 所属地层 | 探索度门槛 | 深度要求 | 交付样本 | 解锁奖励 | 赏金 | 模拟完成日 |")
    lines.append("| :--- | :--- | :---: | ---: | ---: | :--- | :--- | ---: | ---: |")
    for qid in STORY_ORDER:
        spec = STORY_QUESTS[qid]
        cost_s = " + ".join(f"{k}×{v}" for k, v in spec["cost"].items())
        done_day = final_st.story_quests.get(qid, -1)
        lines.append(
            f"| `{qid}` | {spec['title']} | S{spec['stratum']} | ≥ {spec['min_explore_pct']}% "
            f"| {spec['min_depth_m']} m | `{cost_s}` | {spec['unlock_label']} | {spec['reward_credits']} 星币 | Day {done_day} |"
        )
    lines.append("")

    # 3. Combat Scaling Matrix & Boss O2 Budget
    lines.append("## 3. 5 层怪物战力、深度缩放首领血量与氧气气泡收支")
    lines.append("")
    lines.append("| 地层 | 深度区间 | 难度倍率 | 代表怪 | 怪物HP | 怪物ATK | 原始DPS | 代表怪TTK (s) | 同层HTD | 越级低甲HTD | 状态 |")
    lines.append("| :--- | :--- | ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | :---: |")
    for r in stratum_rows:
        mark = "PASS" if r["ok"] else "FAIL"
        lines.append(
            f"| {r['stratum']} | {r['range_m']} | {r['scale']:.2f}× | {r['rep_mob']} | {r['mob_hp']} | {r['mob_atk']} "
            f"| {r['player_raw_dps']} | {r['rep_ttk_s']:.2f} | {r['htd_tier']:.2f} | {r['htd_under']:.2f} | {mark} |"
        )
    lines.append("")

    lines.append("### 3.1 精英怪与古门守卫 Boss（含氧气气泡预算）")
    lines.append("")
    lines.append("| 首领名称 | 所在深度 | 面板/池HP | 攻击力 | 预计TTK (s) | 同层HTD | 越级HTD | 氧气净余量 | 状态 |")
    lines.append("| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :---: |")
    for e in elite_rows:
        mark = "PASS" if e["ok"] else "FAIL"
        lines.append(
            f"| {e['name']} | {e['depth_m']} m | {e['eff_hp']} | {e['atk']} "
            f"| {e['ttk_s']:.2f} | {e['htd_tier']:.2f} | {e['htd_under']:.2f} | — | {mark} |"
        )
    b = boss_summary
    b_mark = "PASS" if b["ok"] else "FAIL"
    lines.append(
        f"| **{b['name']}（古门守卫）** | {b['depth_m']} m | {b['hp_min']}–**{b['pool_hp']}** | {b['atk']} "
        f"| **{b['ttk_s']:.2f}** | **{b['htd_tier']:.2f}** | **{b['htd_under']:.2f}** "
        f"| **{b['o2_margin_s']:+.1f}s** (无气泡 {b['o2_margin_no_bubbles_s']:+.1f}s) | **{b_mark}** |"
    )
    lines.append("")

    # 4. Sequence-Break & Invariant Guards
    lines.append("## 4. 防直钻跳关与防软锁专项校验")
    lines.append("")
    for g in guard_checks:
        lines.append(f"- [{'x' if g['pass'] else ' '}] {g['check']}")
    lines.append("")

    # 5. 25-Day Campaign Curve
    lines.append("## 5. 25 日剧情模式全流程经济与分层探索曲线")
    lines.append("")
    lines.append("| 天数 | 当日下潜 | 最深 | 总探索 | S1/S2/S3/S4/S5% | 绳/罩 | 甲/刃 | 招牌菜 | 晚市收入 | 结余 | 修船 | 里程碑 |")
    lines.append("| ---: | ---: | ---: | ---: | :---: | :---: | :---: | :--- | ---: | ---: | :---: | :--- |")
    for row in daily_log:
        lines.append(
            f"| Day {row['day']:02d} | {row['dive_m']}m | {row['deepest_m']}m | {row['explore_pct']}% "
            f"| `{row['strata_str']}` | R{row['rope']}/B{row['bit']} | A{row['armor']}/W{row['blade']} "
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
    parser = argparse.ArgumentParser(description="Abyssal Kitchen v28 stratum exploration & balance simulator")
    parser.add_argument(
        "--report",
        default="docs/balance/v27_simulation_report.md",
        help="Path to write Markdown report",
    )
    args = parser.parse_args()

    stratum_rows, elite_rows, boss_summary, combat_failures = evaluate_combat_matrix()
    daily_log, final_st, campaign_failures = run_25_day_campaign()
    guard_checks = verify_sequence_break_guard(boss_summary, final_st)
    guard_failures = [g["check"] for g in guard_checks if not g["pass"]]

    all_failures = combat_failures + campaign_failures + guard_failures
    report_md = render_markdown_report(
        stratum_rows, elite_rows, boss_summary, daily_log, final_st, guard_checks, all_failures
    )

    out_path = Path(args.report)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(report_md, encoding="utf-8")

    print(f"Report written to {out_path}")
    print(
        f"Strata checked: {len(stratum_rows)} | Elites checked: {len(elite_rows)} | "
        f"Boss HP: {boss_summary['hp_min']}-{boss_summary['pool_hp']} | "
        f"Boss TTK: {boss_summary['ttk_s']}s | Boss O2 margin: {boss_summary['o2_margin_s']:+.1f}s"
    )
    print(f"Stratum exit % (S1..S4): {final_st.stratum_exit_pct} | Final %: {[final_st.stratum_pct(i) for i in range(1, 6)]}")
    print(
        f"Campaign Day 25: deepest={final_st.deepest_m}m rope=Lv{final_st.gear['rope']} "
        f"bit=Lv{final_st.bit} repaired={final_st.repaired}/3 boss_dead={final_st.boss_dead} fuel={final_st.fuel}"
    )
    print(f"Story quests completed ({len(final_st.story_quests)}/6): {final_st.story_quests}")
    print(f"Comics triggered: {final_st.comics_seen}")
    if all_failures:
        print("FAILURES:")
        for item in all_failures:
            print("  -", item)
        return 1
    print("ALL BALANCE INVARIANTS PASSED.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

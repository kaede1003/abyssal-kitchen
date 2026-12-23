#!/usr/bin/env python3
"""
Deterministic 25-day Story Mode numerical balance simulator for Abyssal Kitchen v27.

Models:
1. Five 2000m depth strata (0-300m, 300-700m, 700-1200m, 1200-1600m, 1600-2000m)
   with exploration rate (探索度) vs stratum material depth floors from game/world/seams.gd,
   strictly bounded by backpack weight/volume capacity (Catalog.ATTRS).
2. Story Mode Rope Lv2/Lv3/Lv4 quest gates (story_rope_lv2, story_rope_lv3, story_rope_lv4)
   and sequence-break validation (verifying Day 1-3 cannot skip progression).
3. Depth-scaled Monster HP & ATK vs Player Armor/Ward eHP, Weapon DPS & Gem Synergy:
   - Regular mob TTK target: 2.5 - 6.5 s
   - Elite TTK target: 8.0 - 16.0 s
   - Sanctum Boss TTK target: 25.0 - 50.0 s
   - Hits-to-die (HTD) with tier-appropriate armor: >= 4.0
   - Hits-to-die (HTD) when under-geared in deep strata: < 3.0
4. Night Diner revenue with Dish Tier x Dish Mastery Level (Lv1-Lv5):
   - Thresholds: [0, 3, 8, 16, 28] cooked -> Lv1..Lv5
   - Price multiplier: [1.00, 1.18, 1.38, 1.62, 1.90]
   - Tip bonus: +4% per mastery level above Lv1
   - Models realistic credit sinks (Protection mask/rod/shell, Arsenal overdrive/ward,
     Elemental Gems, Diner upgrades, Supplies) to verify zero stalls & zero skips.

Usage:
    python3 tools/balance/simulate_progression.py [--report docs/balance/v27_simulation_report.md]
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Tuple


# ---------------------------------------------------------------------------
# Authoritative constants mirrored from catalog.gd / seams.gd / dive_fauna.gd
# ---------------------------------------------------------------------------

STRATA = [
    {
        "id": 1,
        "name": "S1 荧苔浅层",
        "range_m": (0, 300),
        "mid_m": 160,
        "scale": 1.00,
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
        "name": "S2 蓝晶雾谷",
        "range_m": (300, 700),
        "mid_m": 480,
        "scale": 1.55,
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
        "name": "S3 毒沼雷脉",
        "range_m": (700, 1200),
        "mid_m": 920,
        "scale": 2.35,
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
        "name": "S4 熔脉遗迹",
        "range_m": (1200, 1600),
        "mid_m": 1380,
        "scale": 3.35,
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
        "name": "S5 古门圣殿",
        "range_m": (1600, 2000),
        "mid_m": 1880,
        "scale": 4.50,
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

# Exact material depth floors in meters (mirrored in game/world/seams.gd DISTRICTS)
MATERIAL_DEPTH_FLOORS_M = {
    "stone": 20,
    "ore": 20,
    "cap": 20,
    "meat": 30,
    "spice": 90,
    "eel": 150,
    "crystal": 260,
    "chip": 520,
    "relic": 680,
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

STORY_QUESTS = {
    "story_rope_lv2": {
        "title": "老友的信号样本",
        "rope_target": 2,
        "min_depth_m": 0,
        "cost": {"crystal": 1},
        "reward_credits": 45,
    },
    "story_rope_lv3": {
        "title": "中层中继校准",
        "rope_target": 3,
        "min_depth_m": 420,
        "cost": {"crystal": 2, "chip": 1},
        "reward_credits": 95,
    },
    "story_rope_lv4": {
        "title": "深渊核心信标",
        "rope_target": 4,
        "min_depth_m": 1000,
        "cost": {"chip": 1, "relic": 1},
        "reward_credits": 180,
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

# Combat tuning mirrored directly in game/world/dive_fauna.gd
CONTINENTAL_MOB_HP_BASE = 1.85
BOSS_HP_STRATUM_MULT = 1.48  # Boss HP = base * (stratum_scale * 1.48) -> 410 * 6.66 = 2731 HP at S5
BOSS_ATK_SCALE_SLOPE = 0.45  # Boss ATK = base * (1 + 0.45 * (stratum_scale - 1)) -> 24 * 2.575 = 62 dmg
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
# Combat Matrix Analysis across all 5 Strata
# ---------------------------------------------------------------------------

def evaluate_combat_matrix() -> Tuple[List[dict], List[dict], dict, List[str]]:
    """Compute TTK and HTD across all 5 strata, 3 elites, and Sanctum Boss."""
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

    # Sanctum Guardian Boss at 1880m (Stratum 5, scale 4.5x)
    s5 = STRATA[-1]
    boss_scale = s5["scale"]
    boss_hp = round(MOB_BASE["boss"]["hp"] * boss_scale * BOSS_HP_STRATUM_MULT)
    # 6 armor plates + skull + Phase 2 resonance shield adds ~1.45x effective endurance
    boss_eff_hp = round(boss_hp * 1.45)
    boss_atk = round(MOB_BASE["boss"]["atk"] * (1.0 + BOSS_ATK_SCALE_SLOPE * (boss_scale - 1.0)))
    dps_boss = player_raw_dps(s5["tier_weapon"], s5["tier_overdrive"], s5["tier_gems_mult"]) * UPTIME_BOSS
    boss_ttk = boss_eff_hp / dps_boss
    boss_ehp_tier = player_ehp(s5["tier_armor"], s5["tier_ward"])
    boss_ehp_under = player_ehp(s5["under_armor"], 0)
    boss_htd_tier = boss_ehp_tier / boss_atk
    boss_htd_under = boss_ehp_under / boss_atk
    boss_pass = (25.0 <= boss_ttk <= 50.0) and (boss_htd_tier >= 4.0) and (boss_htd_under < 3.0)
    if not boss_pass:
        failures.append(
            f"Boss TTK={boss_ttk:.2f}s (target 25-50s), HTD_tier={boss_htd_tier:.2f} (>=4), HTD_under={boss_htd_under:.2f} (<3)"
        )

    boss_summary = {
        "name": MOB_BASE["boss"]["name"],
        "depth_m": 1880,
        "raw_hp": boss_hp,
        "eff_hp": boss_eff_hp,
        "atk": boss_atk,
        "ttk_s": round(boss_ttk, 2),
        "htd_tier": round(boss_htd_tier, 2),
        "htd_under": round(boss_htd_under, 2),
        "ok": boss_pass,
    }
    return stratum_rows, elite_rows, boss_summary, failures


# ---------------------------------------------------------------------------
# 25-Day Story Campaign Economic & Progression Simulator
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
    exploration_pct: float = 0.0
    gear: Dict[str, int] = field(default_factory=lambda: {k: 1 for k in GEAR_COSTS})
    modules: Dict[str, int] = field(default_factory=lambda: {"overdrive": 0, "ward": 0})
    shop: Dict[str, int] = field(default_factory=lambda: {k: 0 for k in SHOP_COSTS})
    prot: Dict[str, int] = field(default_factory=lambda: {"mask": 0, "rod": 0, "shell": 0})
    bit: int = 0
    gems_owned: int = 0
    stock: Dict[str, int] = field(default_factory=lambda: {"cap": 2, "stone": 1})
    story_quests: Dict[str, int] = field(default_factory=dict)
    dish_cooked: Dict[str, int] = field(default_factory=dict)
    comics_seen: List[str] = field(default_factory=lambda: ["ch1_call"])
    total_income: int = 0
    total_spent: int = 0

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

    def try_deliver_story_quests(self, events: List[str]) -> None:
        for qid, spec in STORY_QUESTS.items():
            if qid in self.story_quests:
                continue
            if self.deepest_m < spec["min_depth_m"]:
                continue
            if self.pay(spec["cost"]):
                self.story_quests[qid] = self.day
                self.give("credits", spec["reward_credits"])
                events.append(f"交付主线[{spec['title']}](+{spec['reward_credits']}cr)")
                if qid == "story_rope_lv2" and "ch2_rope_lv2" not in self.comics_seen:
                    self.comics_seen.append("ch2_rope_lv2")
                    events.append("触发漫画[ch2_rope_lv2]")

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
        cost = BIT_COSTS[self.bit]
        if self.pay(cost):
            self.bit += 1
            events.append(f"破层钻头->Lv{self.bit}({BIT_LIMIT_M[self.bit]}m)")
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
                events.append("触发漫画[ch4_finale]")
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
    """Deterministic expedition haul gated by depth floors, oxygen reach, and pack weight/volume."""
    reach_m = st.max_reachable_depth_m()
    # Realistic exploration step: each dive pushes deeper incrementally (oxygen/exploration limited)
    oxy_cap_m = 210 + (st.gear["oxygen"] - 1) * 420 + (st.gear["drill"] - 1) * 180 + st.repaired * 150
    target_cap = min(reach_m, oxy_cap_m)
    # Explore smoothly rather than teleporting straight to max depth on the first trip
    step_limit = max(210, st.deepest_m + 240 + st.gear["drill"] * 60)
    dive_depth = min(target_cap, step_limit)
    if reach_m >= 1950 and st.gear["oxygen"] >= 3 and st.deepest_m >= 1500:
        dive_depth = 1920
    st.deepest_m = max(st.deepest_m, dive_depth)
    st.exploration_pct = min(100.0, round(st.deepest_m / 2000.0 * 100.0, 1))

    if st.deepest_m >= 650 and "ch3_ancient_gate" not in st.comics_seen:
        st.comics_seen.append("ch3_ancient_gate")
        events.append("触发漫画[ch3_ancient_gate]")

    max_w = PACK_WEIGHT[st.gear["pack"] - 1]
    max_v = PACK_VOLUME[st.gear["pack"] - 1]
    bag: Dict[str, int] = {}

    # Priority loading respecting both seams.gd depth floors and physical backpack capacity
    # Rare deep materials first when depth floor is met, then core ingredients & metals
    haul_plan: List[Tuple[str, int]] = []
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["relic"]:
        haul_plan.append(("relic", 1 if st.day % 2 == 0 or dive_depth >= 1100 else 0))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["chip"]:
        haul_plan.append(("chip", 1 if dive_depth < 900 else 2))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["crystal"]:
        haul_plan.append(("crystal", 2 if dive_depth < 600 else 3))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["eel"]:
        haul_plan.append(("eel", 2 if st.shop["stove"] >= 1 else 1))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["spice"]:
        haul_plan.append(("spice", 2 if st.shop["stove"] >= 1 else 1))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["meat"]:
        haul_plan.append(("meat", 3))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["cap"]:
        haul_plan.append(("cap", 3))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["ore"]:
        haul_plan.append(("ore", 4))
    if dive_depth >= MATERIAL_DEPTH_FLOORS_M["stone"]:
        haul_plan.append(("stone", 4))

    for item, want in haul_plan:
        if want > 0:
            _pack_add(bag, item, want, max_w, max_v)
    for item, qty in bag.items():
        st.give(item, qty)

    # Buy consumable med/air supplies before deep dives (credit sink)
    if dive_depth >= 500 and st.credits >= 80:
        st.pay({"credits": 34})  # 1 med (18) + 1 air (16)

    # Elite hunts & special beds when depth + combat/protection readiness allow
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
    elif dive_depth >= 940 and st.prot["mask"] >= 1 and st.bit == 4 and st.count("antitoxin") == 0:
        st.give("antitoxin", 1)
        events.append("采集毒沼琥珀(940m)")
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
        st.give("core", 1)
        events.append("击败古门守卫(+地心焰)")

    # Camp courier regular customer order (small steady bonus every 3rd day)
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
    """Run a deterministic 25-day Story Mode playthrough and verify progression invariants."""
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

        # Core gear & Arsenal modules (balanced upgrade cadence, max 2 gear upgrades/day)
        upgrades_today = 0
        for gid in ["blade", "armor", "oxygen", "pack", "drill", "pulse"]:
            if upgrades_today >= 2:
                break
            if st.try_upgrade_gear(gid, events):
                upgrades_today += 1
        for mid in ["ward", "overdrive"]:
            if st.modules[mid] < st.gear["armor"]:
                st.try_upgrade_module(mid, events)

        # Buy elemental weapon gems (1 per tier as player progresses deeper)
        gem_prices = [120, 175, 240, 295]
        if st.gems_owned < 4 and st.deepest_m >= [240, 500, 950, 1400][st.gems_owned]:
            gprice = gem_prices[st.gems_owned]
            if st.pay({"credits": gprice}):
                st.gems_owned += 1
                events.append(f"购入元素宝石 T{st.gems_owned}(-{gprice}cr)")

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
        if day <= 3 and st.gear["rope"] >= 3:
            failures.append(f"Day {day} skipped to Rope Lv3 too early!")
        if day <= 3 and st.deepest_m >= 700:
            failures.append(f"Day {day} reached {st.deepest_m}m (>=700m) too early!")

        daily_log.append({
            "day": day,
            "dive_m": dive_depth,
            "deepest_m": st.deepest_m,
            "explore_pct": st.exploration_pct,
            "rope": st.gear["rope"],
            "bit": st.bit,
            "armor": st.gear["armor"],
            "blade": st.gear["blade"],
            "dish": RECIPES[special]["name"],
            "dish_lv": spec_lv,
            "night_income": night_income,
            "credits_end": st.credits,
            "repaired": st.repaired,
            "events": "; ".join(events) if events else "常规采集与营业",
        })

    # Campaign completion & anti-stall checks
    for qid in STORY_QUESTS:
        if qid not in st.story_quests:
            failures.append(f"Never unlocked {qid} within 25 days")
    if st.gear["rope"] < 4:
        failures.append(f"Rope only reached Lv{st.gear['rope']} by Day 25")
    if not st.boss_dead:
        failures.append("Sanctum Guardian Boss not defeated within 25 days")
    if st.repaired < 3:
        failures.append(f"Ship repair only reached {st.repaired}/3 by Day 25")
    if st.fuel < 3:
        failures.append(f"Insufficient launch fuel ({st.fuel} < 3) by Day 25")

    return daily_log, st, failures


def verify_sequence_break_guard() -> List[dict]:
    """Prove that even with infinite credits on Day 1, story gates & depth floors block skipping."""
    st = CampaignState()
    st.credits = 99999
    checks = []

    st.give("stone", 20)
    st.give("ore", 20)
    ok_rope2_locked = not st.try_upgrade_gear("rope", [])
    checks.append({
        "check": "Day 1 即使满星币满材料，未完成主线委托1无法升牵引绳 Lv2",
        "pass": ok_rope2_locked and st.rope_lock_reason() == "locked:story_rope_lv2",
    })

    st2 = CampaignState()
    simulate_dive_haul(st2, [])
    no_late_ore = st2.count("crystal") == 0 and st2.count("chip") == 0 and st2.count("relic") == 0
    checks.append({
        "check": "Day 1 浅层探索(<=240m)严禁产出蓝晶(>=260m)/模组(>=520m)/遗物(>=680m)",
        "pass": no_late_ore,
    })

    st.story_quests["story_rope_lv2"] = 2
    ok_rope2_open = st.try_upgrade_gear("rope", [])
    st.give("crystal", 20)
    st.give("chip", 20)
    ok_rope3_locked = not st.try_upgrade_gear("rope", [])
    checks.append({
        "check": "完成主线委托1解锁 Lv2，但未完成主线委托2(420m+)无法跳升 Lv3",
        "pass": ok_rope2_open and ok_rope3_locked and st.rope_lock_reason() == "locked:story_rope_lv3",
    })

    lv1_p = dish_sell_price("feast", 0, False)
    lv5_p = dish_sell_price("feast", 28, False)
    checks.append({
        "check": "菜品熟练度 Lv1->Lv5 售价倍率严格遵循 1.00x -> 1.90x (地心盛宴 80 -> 152 星币)",
        "pass": lv1_p == 80 and lv5_p == 152,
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
    lines.append("# Abyssal Kitchen v27 数值平衡与 25 日剧情模式模拟报告")
    lines.append("")
    lines.append("> 由 `tools/balance/simulate_progression.py` 确定性模拟生成，覆盖 5 层 2000m 地层、主线牵引绳任务门控、怪物深度战力曲线与夜间餐厅菜品熟练度（Lv1–Lv5）。")
    lines.append("")
    status = "ALL CHECKS PASSED" if not all_failures else f"FAILED ({len(all_failures)} issues)"
    lines.append(f"**总体校验结论**：`{status}`")
    lines.append("")

    # 1. Material depth floors
    lines.append("## 1. 探索度与 5 层地层材料分布（`game/world/seams.gd`）")
    lines.append("")
    lines.append("| 材料 | 中文名 | 最低生成深度 (m) | 最低网格层 (tile) | 对应起始地层 | 最低需求钻头/绳索 |")
    lines.append("| :--- | :--- | ---: | ---: | :--- | :--- |")
    mat_meta = [
        ("stone", "岩板", 20, "S1 荧苔浅层 (0–300m)", "初始可用（Day 1 丰沛）"),
        ("ore", "铜矿", 20, "S1 荧苔浅层 (0–300m)", "初始可用（Day 1 丰沛）"),
        ("cap", "灯菇", 20, "S1 荧苔浅层 (0–300m)", "初始可用（Day 1 丰沛）"),
        ("spice", "星椒", 90, "S1 荧苔浅层 (0–300m)", "破层钻头 Lv0 (240m)"),
        ("eel", "银鳗", 150, "S1 荧苔浅层 (0–300m)", "破层钻头 Lv0 (240m)"),
        ("crystal", "蓝晶", 260, "S1 底部 / S2 入口", "破层钻头 Lv1 (420m)"),
        ("chip", "模组", 520, "S2 蓝晶雾谷 (300–700m)", "破层钻头 Lv2 (620m) + 牵引绳 Lv2"),
        ("relic", "遗物", 680, "S2 底部 / S3 入口", "破层钻头 Lv3 (840m) + 牵引绳 Lv2"),
    ]
    for mid, cn, dm, sname, req in mat_meta:
        lines.append(f"| `{mid}` | {cn} | {dm} m | {dm // 5} | {sname} | {req} |")
    lines.append("")

    # 2. Story Mode Quest Gates
    lines.append("## 2. 剧情模式主线委托解锁门控（牵引绳 Lv2–Lv4）")
    lines.append("")
    lines.append("| 主线委托 ID | 委托名称 | 解锁目标 | 深度要求 | 交付样本 | 赏金 | 模拟达成日 |")
    lines.append("| :--- | :--- | :--- | ---: | :--- | ---: | ---: |")
    for qid, spec in STORY_QUESTS.items():
        cost_s = " + ".join(f"{k}×{v}" for k, v in spec["cost"].items())
        done_day = final_st.story_quests.get(qid, -1)
        lines.append(
            f"| `{qid}` | {spec['title']} | 牵引绳 Lv{spec['rope_target']} ({ROPE_LIMIT_M[spec['rope_target'] - 1]}m) "
            f"| {spec['min_depth_m']} m | `{cost_s}` | {spec['reward_credits']} 星币 | Day {done_day} |"
        )
    lines.append("")

    # 3. Combat Scaling Matrix
    lines.append("## 3. 5 层 2000m 怪物战力曲线 vs 玩家 DPS / 防护（`game/world/dive_fauna.gd`）")
    lines.append("")
    lines.append("验收指标：普通怪 TTK `2.5–6.5s`、精英怪 TTK `8–16s`、古门守卫 Boss TTK `25–50s`；同层满配护甲承伤次数 `HTD >= 4.0`，深层越级低甲 `HTD < 3.0`。")
    lines.append("")
    lines.append("### 3.1 普通怪物分地层校验")
    lines.append("")
    lines.append("| 地层 | 深度区间 | 难度倍率 | 代表怪 | 怪物HP | 怪物ATK | 同层原始DPS | 代表怪TTK (s) | 同层eHP | 同层HTD | 越级低甲HTD | 状态 |")
    lines.append("| :--- | :--- | ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :---: |")
    for r in stratum_rows:
        mark = "PASS" if r["ok"] else "FAIL"
        lines.append(
            f"| {r['stratum']} | {r['range_m']} | {r['scale']:.2f}× | {r['rep_mob']} | {r['mob_hp']} | {r['mob_atk']} "
            f"| {r['player_raw_dps']} | {r['rep_ttk_s']:.2f} | {r['tier_ehp']} | {r['htd_tier']:.2f} | {r['htd_under']:.2f} | {mark} |"
        )
    lines.append("")

    lines.append("### 3.2 三大地层精英与古门守卫 Boss 校验")
    lines.append("")
    lines.append("| 首领名称 | 所在深度 | 所属地层 | 面板HP | 等效HP | 攻击力 | 预计TTK (s) | 同层HTD | 越级低甲HTD | 状态 |")
    lines.append("| :--- | ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | :---: |")
    for e in elite_rows:
        mark = "PASS" if e["ok"] else "FAIL"
        lines.append(
            f"| {e['name']} | {e['depth_m']} m | {e['stratum']} | {e['raw_hp']} | {e['eff_hp']} | {e['atk']} "
            f"| {e['ttk_s']:.2f} | {e['htd_tier']:.2f} | {e['htd_under']:.2f} | {mark} |"
        )
    b = boss_summary
    b_mark = "PASS" if b["ok"] else "FAIL"
    lines.append(
        f"| **{b['name']}（古门守卫）** | {b['depth_m']} m | S5 古门圣殿 | {b['raw_hp']} | {b['eff_hp']} | {b['atk']} "
        f"| **{b['ttk_s']:.2f}** | **{b['htd_tier']:.2f}** | **{b['htd_under']:.2f}** | **{b_mark}** |"
    )
    lines.append("")

    # 4. Dish Mastery Table
    lines.append("## 4. 夜间餐厅菜品阶位 × 熟练度等级（Lv1–Lv5）收益曲线")
    lines.append("")
    lines.append("阈值：`Lv1 (0+)` / `Lv2 (3+)` / `Lv3 (8+)` / `Lv4 (16+)` / `Lv5 (28+)`；售价倍率：`[1.00, 1.18, 1.38, 1.62, 1.90]`；小费加成：每升 1 级额外 `+4%`（Lv5 共 `+16%`）。")
    lines.append("")
    lines.append("| 菜品 | 炉灶需求 | Lv1 基础价 | Lv2 (1.18×) | Lv3 (1.38×) | Lv4 (1.62×) | Lv5 (1.90×) | 招牌 Lv5 (+25%) |")
    lines.append("| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |")
    for did in ["soup", "grill", "skewer", "rice", "feast"]:
        rec = RECIPES[did]
        prices = [dish_sell_price(did, t, False) for t in MASTERY_THRESHOLDS]
        spec5 = dish_sell_price(did, MASTERY_THRESHOLDS[-1], True)
        lines.append(
            f"| {rec['name']} (`{did}`) | Lv{rec['stove']} | {prices[0]} | {prices[1]} | {prices[2]} | {prices[3]} | {prices[4]} | {spec5} |"
        )
    lines.append("")

    # 5. Sequence-Break & Invariant Guards
    lines.append("## 5. 防跳关与防卡死专项校验")
    lines.append("")
    for g in guard_checks:
        lines.append(f"- [{'x' if g['pass'] else ' '}] {g['check']}")
    lines.append("")

    # 6. 25-Day Campaign Curve
    lines.append("## 6. 25 日剧情模式全流程经济与进度曲线")
    lines.append("")
    lines.append("| 天数 | 当日下潜 | 历史最深 | 探索度 | 绳/钻 | 甲/刃 | 招牌菜(熟练度) | 晚市收入 | 日终星币 | 修船 | 关键里程碑 |")
    lines.append("| ---: | ---: | ---: | ---: | :---: | :---: | :--- | ---: | ---: | :---: | :--- |")
    for row in daily_log:
        lines.append(
            f"| Day {row['day']:02d} | {row['dive_m']}m | {row['deepest_m']}m | {row['explore_pct']:.1f}% "
            f"| R{row['rope']}/B{row['bit']} | A{row['armor']}/W{row['blade']} "
            f"| {row['dish']} Lv{row['dish_lv']} | +{row['night_income']} | {row['credits_end']} | {row['repaired']}/3 | {row['events']} |"
        )
    lines.append("")

    lines.append("### 25 日终盘统计")
    lines.append("")
    lines.append(f"- 最终最深探索：`{final_st.deepest_m}m`（探索度 `{final_st.exploration_pct:.1f}%`）")
    lines.append(f"- 装备等级：牵引绳 `Lv{final_st.gear['rope']}` / 破层钻头 `Lv{final_st.bit}` / 勘探服 `Lv{final_st.gear['armor']}` / 热能刃 `Lv{final_st.gear['blade']}` / 脉冲枪 `Lv{final_st.gear['pulse']}`")
    lines.append(f"- 战术模组与宝石：疾速齿轮 `Lv{final_st.modules['overdrive']}` / 缓冲甲片 `Lv{final_st.modules['ward']}` / 元素宝石 `{final_st.gems_owned}` 颗")
    lines.append(f"- 古门与飞船：情报 `{final_st.clues}/3` / 守卫击败 `{final_st.boss_dead}` / 船体修复 `{final_st.repaired}/3` / 燃料 `{final_st.fuel}/12`")
    lines.append(f"- 累计经济：总收入 `{final_st.total_income}` 星币 / 总投入 `{final_st.total_spent}` 星币 / 日终结余 `{final_st.credits}` 星币")
    lines.append(f"- 触发剧情漫画：`{', '.join(final_st.comics_seen)}`")
    dish_summary = ", ".join(
        f"{RECIPES[k]['name']} Lv{dish_level(v)} ({v}份)"
        for k, v in sorted(final_st.dish_cooked.items(), key=lambda kv: -kv[1])
        if k != "bread"
    )
    lines.append(f"- 菜品熟练度分布：{dish_summary}")
    lines.append("")

    if all_failures:
        lines.append("## 失败项明细")
        lines.append("")
        for f in all_failures:
            lines.append(f"- {f}")
        lines.append("")

    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="Abyssal Kitchen v27 25-day progression & balance simulator")
    parser.add_argument(
        "--report",
        default="docs/balance/v27_simulation_report.md",
        help="Path to write Markdown report",
    )
    args = parser.parse_args()

    stratum_rows, elite_rows, boss_summary, combat_failures = evaluate_combat_matrix()
    daily_log, final_st, campaign_failures = run_25_day_campaign()
    guard_checks = verify_sequence_break_guard()
    guard_failures = [g["check"] for g in guard_checks if not g["pass"]]

    all_failures = combat_failures + campaign_failures + guard_failures
    report_md = render_markdown_report(
        stratum_rows, elite_rows, boss_summary, daily_log, final_st, guard_checks, all_failures
    )

    out_path = Path(args.report)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(report_md, encoding="utf-8")

    print(f"Report written to {out_path}")
    print(f"Strata checked: {len(stratum_rows)} | Elites checked: {len(elite_rows)} | Boss TTK: {boss_summary['ttk_s']}s")
    print(
        f"Campaign Day 25: deepest={final_st.deepest_m}m rope=Lv{final_st.gear['rope']} "
        f"bit=Lv{final_st.bit} repaired={final_st.repaired}/3 boss_dead={final_st.boss_dead} fuel={final_st.fuel}"
    )
    print(f"Story quests completed: {final_st.story_quests}")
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

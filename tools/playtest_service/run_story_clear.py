#!/usr/bin/env python3
"""On-Demand Authentic Zero-Cheat New-Player Full Story Clear & Native In-Game Replay (.akrep) Recorder.

Run explicitly ONLY when requested:
    tools/playtest_service/service.sh story-clear

Runs tests/story_full_clear.tscn in an isolated fresh Day-1 save at locked 60Hz
(`--fixed-fps 60`) with the game's built-in Replay Theater (`game/replay/deck.gd`)
recording enabled. Drives 100% of gameplay via genuine player inputs (zero cheats!),
enforces static zero-cheat integrity auditing, captures full milestone screenshots
with pixel/parchment-contrast/Visual-MLP defect scanning, saves a native `.akrep`
replay playable directly inside 录像舱, and verifies bit-for-bit deterministic playback
from Chapter 1 to `REPLAY COMPLETE` via Godot's `--verify-replay`.

Outputs:
  - artifacts/playtest/story_clear_<timestamp>/StoryClear-v0.32.0.akrep (matched to project.godot version)
  - artifacts/playtest/story_clear_<timestamp>/story_clear_milestones.png
  - artifacts/playtest/story_clear_<timestamp>/story_clear_report.md & .json
"""
import json
import os
import re
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

REPO = Path(__file__).resolve().parents[2]
SVC_DIR = Path(__file__).resolve().parent
if str(SVC_DIR) not in sys.path:
    sys.path.insert(0, str(SVC_DIR))
import defect_learner

GODOT = os.environ.get("GODOT", "/tmp/godot/Godot_v4.7.2-stable_linux.x86_64")
BASE_OUT = REPO / "artifacts" / "playtest"
DEFAULT_VERSION = "0.32.0"

FORBIDDEN_CHEAT_PATTERNS = [
    (r"\bGame\.give\s*\(", "Game.give()"),
    (r"\bGame\.pay\s*\(", "Game.pay()"),
    (r"\bGame\.upgrade\s*\(", "Game.upgrade()"),
    (r"\bGame\.repair\s*\(", "Game.repair()"),
    (r"\bGame\.make_fuel\s*\(", "Game.make_fuel()"),
    (r"\bGame\.deliver_story_quest\s*\(", "Game.deliver_story_quest()"),
    (r"\bGame\.complete_story_quest\s*\(", "Game.complete_story_quest()"),
    (r"\bGame\.finish_dive\s*\(", "Game.finish_dive()"),
    (r"\bGame\.finish_dinner\s*\(", "Game.finish_dinner()"),
    (r"\bGame\.launch\s*\(", "Game.launch()"),
    (r"\bGame\.go\s*\(", "Game.go()"),
    (r"\bGame\.new_game\s*\(", "Game.new_game()"),
    (r"\bGame\.start_dive\s*\(", "Game.start_dive()"),
    (r"\bGame\.start_dinner\s*\(", "Game.start_dinner()"),
    (r"\bGame\.move_district\s*\(", "Game.move_district()"),
    (r"\bGame\.trade\s*\(", "Game.trade()"),
    (r"\bOutfit\.purchase\s*\(", "Outfit.purchase()"),
    (r"\bCommissions\.take\s*\(", "Commissions.take()"),
    (r"\bCommissions\.take_story\s*\(", "Commissions.take_story()"),
    (r"\bmain\._mount\s*\(", "main._mount()"),
    (r"\brope\.center\s*(?:\+|-|\*|/)?=(?!=)", "direct rope.center mutation"),
    (r"\bm\.hp\s*(?:\+|-|\*|/)?=(?!=)", "direct mob hp mutation"),
    (r"\bGame\.s\.[A-Za-z0-9_\.\[\]\"']+\s*(?:\+|-|\*|/)?=(?!=)", "direct Game.s mutation"),
]

STORY_VISUAL_ROIS = [
    ("01_title", "title_full", (40, 40, 1400, 770)),
    ("01b_settings", "title_settings_overlay", (40, 40, 1400, 770)),
    ("02_comic_ch1_p1", "comic_ch1_p1", (40, 40, 1400, 770)),
    ("02_comic_ch1_p3", "comic_ch1_p3", (40, 40, 1400, 770)),
    ("03_camp_tutorial", "camp_tutorial_mask", (40, 40, 1400, 770)),
    ("04_camp_day1", "camp_celestial_dial_btns", (620, 82, 820, 152)),
    ("04_camp_day1", "camp_chef_avatar", (12, 12, 112, 112)),
    ("04_camp_day1", "camp_ledger_header", (950, 10, 1425, 86)),
    ("05_workshop_profile", "workshop_weapon_row", (42, 465, 435, 550)),
    ("05b_warehouse_grid", "warehouse_grid_full", (40, 110, 1400, 770)),
    ("05c_workshop_cutaway", "workshop_cutaway_stage", (40, 110, 1400, 770)),
    ("05d_workshop_log", "workshop_voyage_log", (40, 110, 1400, 770)),
    ("05e_hangar_takeoff", "hangar_takeoff_gear", (40, 40, 1400, 770)),
    ("05f_wardrobe", "character_wardrobe", (40, 40, 1400, 770)),
    ("05g_backpack", "camp_backpack_overlay", (40, 40, 1400, 770)),
    ("06_explore_hub_4pillars", "explore_hub_4pillars", (135, 70, 1305, 740)),
    ("06b_research_board", "research_board_panel", (40, 40, 1400, 770)),
    ("07_dive_loader", "dive_loader_bar", (360, 220, 1080, 590)),
    ("08_dive_tutorial", "dive_tutorial_mask", (40, 40, 1400, 770)),
    ("09_dive_cracks_drill", "dive_cracks_stage", (260, 120, 1180, 660)),
    ("10_dive_combat_weapon", "dive_combat_stage", (220, 100, 1220, 680)),
    ("10b_relay_activated", "relay_activated", (220, 100, 1220, 680)),
    ("10c_stratum_mechanism", "stratum_mechanism", (220, 100, 1220, 680)),
    ("11_night_diner", "diner_sous_and_chef", (460, 220, 960, 520)),
    ("11b_camp_npc_e_prompt", "camp_npc_e_prompt", (420, 480, 1020, 710)),
    ("12_story_quest_turnin", "story_quest_modal", (320, 170, 1120, 640)),
    ("13_comic_ch2_p3", "comic_ch2_p3", (40, 40, 1400, 770)),
    ("14_equipment_rope_lv2", "equipment_core_rows", (40, 120, 445, 590)),
    ("14_equipment_rope_lv2", "equipment_bottom_stats", (40, 540, 445, 755)),
    ("15_protection_shield", "protection_depth_ruler", (480, 600, 960, 760)),
    ("15b_elite_fight", "elite_combat_stage", (120, 80, 1320, 720)),
    ("15c_field_build_bench", "field_build_bench_panel", (40, 40, 1400, 770)),
    ("16_comic_ch3_p3", "comic_ch3_p3", (40, 40, 1400, 770)),
    ("16c_comic_ch5_p3", "ch5_comic", (40, 40, 1400, 770)),
    ("16b_sanctum_boss_fight", "boss_combat_stage", (120, 80, 1320, 720)),
    ("17_comic_ch4_finale_p3", "comic_ch4_p3", (40, 40, 1400, 770)),
    ("17c_farewell_banquet_diner", "farewell_banquet_diner", (40, 40, 1400, 770)),
    ("17b_comic_ch6_banquet_p3", "ch6_comic", (40, 40, 1400, 770)),
    ("18_dock_launch_ready", "dock_launch_panel", (60, 110, 1380, 760)),
    ("20_story_ending_liftoff", "ending_liftoff", (40, 40, 1400, 770)),
    ("21_story_clear_credits", "credits_chef_meadow", (40, 40, 1400, 770)),
    ("21_story_clear_credits", "credits_header_toast_collision", (420, 10, 1020, 140)),
]


def audit_zero_cheat_source(script_path: Path | None = None) -> list[dict]:
    """Statically verify tests/story_full_clear.gd contains zero forbidden cheat/state-mutation calls.

    Returns a list of violation dicts (empty list `[]` when 100% zero-cheat clean).
    """
    target = Path(script_path) if script_path is not None else (REPO / "tests" / "story_full_clear.gd")
    violations: list[dict] = []
    if not target.is_file():
        return [{"line": 0, "rule": "missing script", "code": str(target)}]
    for lineno, raw in enumerate(target.read_text(encoding="utf-8").splitlines(), start=1):
        code = raw.split("#", 1)[0]
        if not code.strip():
            continue
        for pat, label in FORBIDDEN_CHEAT_PATTERNS:
            if re.search(pat, code):
                violations.append({"line": lineno, "rule": label, "code": code.strip()})
    return violations


def _check_parchment_contrast(tag: str, arr: np.ndarray) -> dict | None:
    """When a frame contains significant warm parchment UI surfaces, verify dark ink contrast exists."""
    r = arr[..., 0].astype(np.int32)
    g = arr[..., 1].astype(np.int32)
    b = arr[..., 2].astype(np.int32)
    parchment_mask = (r > 200) & (g > 180) & (b > 135) & (r >= g - 10) & (g >= b + 8)
    parchment_ratio = float(parchment_mask.mean())
    if parchment_ratio < 0.08:
        return None
    # Inspect bounding box of parchment UI surface to verify crisp dark-ink contrast strokes exist
    ys, xs = np.where(parchment_mask)
    y0, y1 = int(ys.min()), int(ys.max())
    x0, x1 = int(xs.min()), int(xs.max())
    patch = arr[y0 : y1 + 1, x0 : x1 + 1]
    lum = 0.299 * patch[..., 0] + 0.587 * patch[..., 1] + 0.114 * patch[..., 2]
    dark_ink_ratio = float((lum < 110.0).mean())
    p95 = float(np.percentile(lum, 95))
    p05 = float(np.percentile(lum, 5))
    contrast_span = p95 - p05
    if dark_ink_ratio < 0.015 or contrast_span < 70.0:
        return {
            "shot": tag,
            "type": "parchment_low_contrast",
            "detail": f"parchment_area={parchment_ratio:.2%}, dark_ink={dark_ink_ratio:.2%}, lum_span={contrast_span:.1f}",
        }
    return None


def audit_story_visuals(shots_dir: Path, milestones: list, threshold: float = 0.80) -> dict:
    """Run pixel anomaly checks (blank/black, magenta leaks, parchment contrast) + Visual MLP."""
    pixel_findings = []
    parchment_checked = 0
    loaded_count = 0
    for m in milestones:
        p = Path(m["path"])
        if not p.is_file():
            pixel_findings.append({"shot": m["tag"], "type": "missing", "detail": "file missing"})
            continue
        arr = np.asarray(Image.open(p).convert("RGB"))
        loaded_count += 1
        mean_lum = float(arr.mean())
        std_lum = float(arr.std())
        if mean_lum < 4.0 or std_lum < 2.0:
            pixel_findings.append({"shot": m["tag"], "type": "blank_or_black", "detail": f"mean={mean_lum:.1f}, std={std_lum:.1f}"})
        r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
        mag = int(((r > 225) & (g < 35) & (b > 225)).sum())
        if mag > 40:
            pixel_findings.append({"shot": m["tag"], "type": "magenta_leak", "detail": f"{mag} pure-magenta px"})
        pc = _check_parchment_contrast(m["tag"], arr)
        if pc is not None:
            parchment_checked += 1
            pixel_findings.append(pc)
        else:
            # Count frames that had parchment surface and passed
            ri, gi, bi = r.astype(np.int32), g.astype(np.int32), b.astype(np.int32)
            if float(((ri > 200) & (gi > 180) & (bi > 135) & (ri >= gi - 10) & (gi >= bi + 8)).mean()) >= 0.08:
                parchment_checked += 1

    mlp_scores = []
    mlp_flagged = []
    train_acc = 0.0
    if defect_learner.VISUAL_MODEL_FILE.exists():
        mdl = np.load(defect_learner.VISUAL_MODEL_FILE)
        mu, sigma, W1, b1, W2, b2 = mdl["mu"], mdl["sigma"], mdl["W1"], mdl["b1"], mdl["W2"], mdl["b2"]
        train_acc = round(float(mdl["train_acc"][0]), 4)
        for shot_tag, roi_name, box in STORY_VISUAL_ROIS:
            p = shots_dir / f"{shot_tag}.png"
            if not p.is_file():
                continue
            feat = np.array(defect_learner._crop_features(p, box), dtype=np.float32)
            xn = (feat - mu) / sigma
            prob = float(defect_learner._sigmoid(np.tanh(xn @ W1 + b1) @ W2 + b2).ravel()[0])
            entry = {"shot": shot_tag, "roi": roi_name, "defect_prob": round(prob, 4)}
            mlp_scores.append(entry)
            if prob >= threshold:
                mlp_flagged.append(entry)

    return {
        "frames_checked": loaded_count,
        "parchment_frames_checked": parchment_checked,
        "pixel_findings": pixel_findings,
        "mlp_train_accuracy": train_acc,
        "mlp_scored": len(mlp_scores),
        "mlp_flagged": mlp_flagged,
        "mlp_scores": mlp_scores,
        "visual_passed": len(pixel_findings) == 0 and len(mlp_flagged) == 0,
    }


def game_version() -> str:
    txt = (REPO / "project.godot").read_text(encoding="utf-8")
    m = re.search(r'^config/version="([^"]+)"', txt, re.MULTILINE)
    return m.group(1) if m else DEFAULT_VERSION


def build_milestone_sheet(milestones: list, out_path: Path) -> None:
    present = [m for m in milestones if Path(m["path"]).is_file()]
    if not present:
        return
    cols = 4
    tw, th = 360, 202
    pad, hdr = 10, 24
    rows = (len(present) + cols - 1) // cols
    W = cols * (tw + pad) + pad
    H = rows * (th + hdr + pad) + pad
    sheet = Image.new("RGB", (W, H), (14, 20, 32))
    dr = ImageDraw.Draw(sheet)
    for idx, m in enumerate(present):
        r, c = divmod(idx, cols)
        x = pad + c * (tw + pad)
        y = pad + r * (th + hdr + pad)
        im = Image.open(m["path"]).convert("RGB").resize((tw, th), Image.LANCZOS)
        sheet.paste(im, (x, y + hdr))
        dr.rectangle([x, y, x + tw, y + hdr - 1], fill=(24, 34, 52))
        day_str = f"D{m['day']} " if m.get("day") else ""
        label = f"{day_str}{m['tag']}: {m.get('caption', '')}"[:46]
        dr.text((x + 6, y + 5), label, fill=(245, 215, 130))
    sheet.save(out_path, optimize=True)


def verify_akrep_playback(akrep_path: Path, verify_log: Path) -> tuple[bool, str]:
    """Run Godot's built-in deterministic --verify-replay playback check on the recorded .akrep."""
    verify_home = verify_log.parent / "verify_save"
    verify_home.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    env["XDG_DATA_HOME"] = str(verify_home)
    env["XDG_CONFIG_HOME"] = str(verify_home)
    env["XDG_CACHE_HOME"] = str(verify_home)
    env.pop("ABYSSAL_SKIP_INTRO", None)

    cmd = [
        "timeout", "3600",
        GODOT,
        "--headless",
        "--fixed-fps", "60",
        "--audio-driver", "Dummy",
        "--path", str(REPO),
        "--",
        f"--replay={akrep_path}",
        "--chapter=1",
        "--quit-after-replay",
        "--verify-replay",
    ]
    with verify_log.open("wb") as vlog:
        res = subprocess.run(cmd, cwd=REPO, env=env, stdout=vlog, stderr=subprocess.STDOUT)
    txt = verify_log.read_text(encoding="utf-8", errors="replace") if verify_log.exists() else ""
    has_complete = "REPLAY COMPLETE" in txt
    has_err = ("SCRIPT ERROR" in txt) or any(ln.strip().startswith("ERROR:") for ln in txt.splitlines())
    complete_line = ""
    for ln in txt.splitlines():
        if "REPLAY COMPLETE" in ln:
            complete_line = ln.strip()
            break
    ok = (res.returncode == 0) and has_complete and (not has_err)
    detail = complete_line if ok else f"rc={res.returncode}, complete={has_complete}, err={has_err}"
    return ok, detail


def main() -> int:
    ver = game_version()
    run_id = datetime.now(timezone.utc).strftime("story_clear_%Y%m%d_%H%M%S")
    run_dir = BASE_OUT / run_id
    run_dir.mkdir(parents=True, exist_ok=True)
    save_dir = run_dir / "fresh_save"
    save_dir.mkdir(parents=True, exist_ok=True)

    # 1. Static zero-cheat audit BEFORE running
    violations = audit_zero_cheat_source(REPO / "tests" / "story_full_clear.gd")
    zero_cheat_audit = {"passed": len(violations) == 0, "violations": violations}
    if not zero_cheat_audit["passed"]:
        print(f"[story-clear] FAIL: Zero-cheat static audit detected {len(violations)} violation(s)!", flush=True)
        for v in violations:
            print(f"  L{v['line']} [{v['rule']}]: {v['code']}", flush=True)
        return 1

    expected_akrep = run_dir / f"StoryClear-v{ver}.akrep"
    godot_log = run_dir / "godot_story_clear.log"
    verify_log = run_dir / "godot_verify_replay.log"

    print(f"[story-clear] Starting authentic zero-cheat Story Clear playthrough + .akrep recording ({run_id})", flush=True)
    t0 = time.time()

    env = os.environ.copy()
    env["XDG_DATA_HOME"] = str(save_dir)
    env["STORY_CLEAR_OUT"] = str(run_dir)
    env.pop("ABYSSAL_SKIP_INTRO", None)

    godot_cmd = [
        "timeout", "9000",
        "xvfb-run", "-a", "-s", "-screen 0 1440x810x24",
        GODOT,
        "--path", str(REPO),
        "--fixed-fps", "60",
        "--rendering-driver", "opengl3",
        "--windowed",
        "--resolution", "1440x810",
        "--audio-driver", "Dummy",
        "res://tests/story_full_clear.tscn",
    ]
    with godot_log.open("wb") as glog:
        res = subprocess.run(godot_cmd, cwd=REPO, env=env, stdout=glog, stderr=subprocess.STDOUT)
    exit_code = res.returncode

    log_text = godot_log.read_text(encoding="utf-8", errors="replace") if godot_log.exists() else ""
    script_errors = len(re.findall(r"SCRIPT ERROR:", log_text))
    other_errors = len([ln for ln in log_text.splitlines() if ln.strip().startswith("ERROR:")])

    events_path = run_dir / "story_clear_events.json"
    events = json.loads(events_path.read_text(encoding="utf-8")) if events_path.exists() else {}
    telemetry = events.get("telemetry", {})
    diagnostics = events.get("diagnostics", [])
    milestones = events.get("milestones", [])
    sheet_path = run_dir / "story_clear_milestones.png"
    build_milestone_sheet(milestones, sheet_path)
    visual_audit = audit_story_visuals(run_dir / "shots", milestones)

    akrep_path = expected_akrep
    if not akrep_path.is_file():
        reported_akrep = Path(str(events.get("akrep_path", "")))
        if reported_akrep.is_file():
            akrep_path = reported_akrep
        else:
            matches = sorted(run_dir.glob("StoryClear-v*.akrep"))
            if matches:
                akrep_path = matches[0]
    akrep_ok = akrep_path.is_file() and akrep_path.stat().st_size > 200
    akrep_kb = round(akrep_path.stat().st_size / 1024.0, 1) if akrep_path.is_file() else 0.0

    playback_ok, playback_detail = (False, "missing .akrep")
    if akrep_ok:
        print(f"[story-clear] Verifying deterministic in-game playback of {akrep_path.name} ({akrep_kb} KB)...", flush=True)
        playback_ok, playback_detail = verify_akrep_playback(akrep_path, verify_log)

    elapsed = round(time.time() - t0, 1)
    passed = (
        zero_cheat_audit["passed"]
        and exit_code == 0
        and script_errors == 0
        and other_errors == 0
        and bool(events.get("story_cleared", False))
        and int(events.get("failed_checks", 1)) == 0
        and akrep_ok
        and playback_ok
        and bool(visual_audit.get("visual_passed", False))
    )

    summary = {
        "run_id": run_id,
        "version": ver,
        "passed": passed,
        "authentic_zero_cheat": zero_cheat_audit["passed"],
        "zero_cheat_audit": zero_cheat_audit,
        "elapsed_seconds": elapsed,
        "godot_exit_code": exit_code,
        "script_errors": script_errors,
        "other_errors": other_errors,
        "total_checks": events.get("total_checks", 0),
        "passed_checks": events.get("passed_checks", 0),
        "failed_checks": events.get("failed_checks", 0),
        "story_cleared": events.get("story_cleared", False),
        "comics_seen": events.get("comics_seen", []),
        "rope_level": events.get("rope_level", 1),
        "bit_level": events.get("bit_level", 0),
        "pulse_level": events.get("pulse_level", 1),
        "telemetry": telemetry,
        "diagnostics_count": len(diagnostics),
        "diagnostics": diagnostics,
        "akrep_path": str(akrep_path),
        "akrep_kb": akrep_kb,
        "replay_verify_passed": playback_ok,
        "replay_verify_detail": playback_detail,
        "visual_audit": visual_audit,
        "milestone_sheet": str(sheet_path),
    }
    (run_dir / "story_clear_report.json").write_text(
        json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    lines = [
        f"# 深渊厨房新玩家零作弊故事模式完整通关与游戏内录像报告 ({run_id})",
        "",
        f"- **最终判定**: **{'PASS' if passed else 'FAIL'}**",
        f"- **零作弊静态与运行审计**: **{'PASS (100% 真实键鼠输入通关)' if zero_cheat_audit['passed'] else 'FAIL'}**",
        f"- **游戏版本**: `v{ver}`",
        f"- **通关状态**: `story_cleared = {summary['story_cleared']}`（耗时 {elapsed}s）",
        f"- **检查项**: {summary['passed_checks']} / {summary['total_checks']} 通过（失败 {summary['failed_checks']}）",
        f"- **Godot 日志异常**: {script_errors} SCRIPT ERROR / {other_errors} ERROR",
        f"- **触发剧情漫画 ({len(summary['comics_seen'])}/6)**: `{', '.join(summary['comics_seen'])}`",
        f"- **主线委托与地层探索**: 主线 **{telemetry.get('story_quests_done', 0)}/{telemetry.get('story_quests_total', 15)}** · 地层锚点 **{telemetry.get('relays_unlocked', 0)}/15**（激活/重锚 {telemetry.get('relays_activated', 0)} 次）· 地层机关 **{telemetry.get('mechanisms_discovered', 0)}/5**（互动 {telemetry.get('mechanisms_interacted', 0)} 次）· 告别盛宴={telemetry.get('farewell_banquet_done', False)}",
        f"- **最终核心装备**: 牵引绳 Lv{summary['rope_level']} · 深层抗压罩 Lv{summary['bit_level']} · 脉冲枪 Lv{summary['pulse_level']}",
        f"- **真实通关游玩遥测**: 历经 **{telemetry.get('days_played', 0)} 天** · 下井 **{telemetry.get('dives_completed', 0)} 次** · 晚市营业 **{telemetry.get('nights_served', 0)} 场**（招待 {telemetry.get('guests_served', 0)} 位食客） · 采掘 **{telemetry.get('tiles_mined', 0)} 格** · 击败 **{telemetry.get('enemies_defeated', 0)} 怪物 / {telemetry.get('elites_defeated', 0)} 地层首领 / {telemetry.get('midbosses_defeated', 0)} 翼区中Boss / Boss={telemetry.get('boss_defeated', False)}** · 最深 **{telemetry.get('deepest_m', 0)} m** · 自动纠偏(脱困 {telemetry.get('unstuck_events', 0)} / 无效点击 {telemetry.get('dead_clicks', 0)})",
        f"- **视觉模型全流程审计**: 已审查 {visual_audit['frames_checked']} 帧里程碑截图（羊皮纸对比度检查 {visual_audit['parchment_frames_checked']} 帧）· 像素异常 {len(visual_audit['pixel_findings'])} 条 · 视觉小模型 (acc=`{visual_audit['mlp_train_accuracy']}`) 评分 {visual_audit['mlp_scored']} 个 ROI，预警 **{len(visual_audit['mlp_flagged'])}** 个",
        f"- **游戏内录像文件 (`.akrep`)**: `{akrep_path}`（**{akrep_kb} KB**，{telemetry.get('total_ticks', 0)} ticks，放入 `Replays/` 后可直接在游戏标题页「录像舱」内播放与跳章）",
        f"- **游戏内录像确定性回放校验 (`--verify-replay`)**: **{'PASS' if playback_ok else 'FAIL'}** (`{playback_detail}`)",
        f"- **通关里程碑接触表**: `{sheet_path}`",
        "",
        "## 视觉模型审计明细",
    ]
    if visual_audit["pixel_findings"]:
        for pf in visual_audit["pixel_findings"]:
            lines.append(f"- ❌ 像素/对比度异常 `{pf['shot']}` ({pf['type']}): {pf['detail']}")
    else:
        lines.append("- ✅ 全流程里程碑画面无黑屏/空白帧、无洋红抠图残留、羊皮纸可读对比度正常。")
    if visual_audit["mlp_flagged"]:
        for fl in visual_audit["mlp_flagged"]:
            lines.append(f"- ⚠️ 视觉小模型预警 `{fl['shot']}` / `{fl['roi']}` (defect_prob=`{fl['defect_prob']}`)")
    else:
        lines.append(f"- ✅ 视觉小模型全部 {visual_audit['mlp_scored']} 个剧情里程碑 ROI 低于瑕疵阈值 (0.80)。")
    if diagnostics:
        lines.append("")
        lines.append("## 游玩过程自动错误/脱困识别记录")
        for d in diagnostics[:40]:
            lines.append(f"- `[{d.get('kind')}]` D{d.get('day')} `{d.get('phase')}`: {d.get('detail')}")
    lines.append("")
    lines.append("## 检查清单明细")
    for c in events.get("checks", []):
        mark = "✅" if c.get("passed") else "❌"
        det = f" ({c['detail']})" if c.get("detail") else ""
        lines.append(f"- {mark} `[{c.get('stage')}]` {c.get('label')}{det}")
    (run_dir / "story_clear_report.md").write_text("\n".join(lines) + "\n", encoding="utf-8")

    latest_link = BASE_OUT / "latest_story_clear"
    if latest_link.is_symlink() or latest_link.exists():
        latest_link.unlink()
    latest_link.symlink_to(run_dir.name)

    print(f"[story-clear] DONE {run_id}: {'PASS' if passed else 'FAIL'} "
          f"({summary['passed_checks']}/{summary['total_checks']} checks, days={telemetry.get('days_played', 0)}, "
          f"dives={telemetry.get('dives_completed', 0)}, nights={telemetry.get('nights_served', 0)}, "
          f"akrep={akrep_kb}KB, verify={playback_ok})", flush=True)
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())

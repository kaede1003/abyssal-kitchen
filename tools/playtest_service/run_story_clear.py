#!/usr/bin/env python3
"""On-Demand New-Player Full Story Clear Playthrough & Native In-Game Replay (.akrep) Recorder.

Run explicitly ONLY when requested:
    tools/playtest_service/service.sh story-clear

Runs tests/story_full_clear.tscn in an isolated fresh Day-1 save at locked 60Hz
(`--fixed-fps 60`) with the game's built-in Replay Theater (`game/replay/deck.gd`)
recording enabled, saves a native `.akrep` replay file playable directly inside
the game's 录像舱 (Replay Theater), and verifies deterministic playback from
Chapter 1 to `REPLAY COMPLETE` using Godot's built-in `--verify-replay` engine check!

Outputs:
  - artifacts/playtest/story_clear_<timestamp>/StoryClear-v<ver>.akrep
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

STORY_VISUAL_ROIS = [
    ("01_title", "title_full", (40, 40, 1400, 770)),
    ("02_comic_ch1_p1", "comic_ch1_p1", (40, 40, 1400, 770)),
    ("02_comic_ch1_p3", "comic_ch1_p3", (40, 40, 1400, 770)),
    ("03_camp_tutorial", "camp_tutorial_mask", (40, 40, 1400, 770)),
    ("04_camp_day1", "camp_celestial_dial_btns", (620, 82, 820, 152)),
    ("04_camp_day1", "camp_chef_avatar", (12, 12, 112, 112)),
    ("04_camp_day1", "camp_ledger_header", (950, 10, 1425, 86)),
    ("05_workshop_profile", "workshop_weapon_row", (42, 465, 435, 550)),
    ("06_explore_hub_4pillars", "explore_hub_4pillars", (135, 70, 1305, 740)),
    ("07_dive_loader", "dive_loader_bar", (360, 220, 1080, 590)),
    ("08_dive_tutorial", "dive_tutorial_mask", (40, 40, 1400, 770)),
    ("09_dive_cracks_drill", "dive_cracks_stage", (260, 120, 1180, 660)),
    ("10_dive_combat_weapon", "dive_combat_stage", (220, 100, 1220, 680)),
    ("11_night_diner", "diner_sous_and_chef", (460, 220, 960, 520)),
    ("12_story_quest_turnin", "story_quest_modal", (320, 170, 1120, 640)),
    ("13_comic_ch2_p3", "comic_ch2_p3", (40, 40, 1400, 770)),
    ("14_equipment_rope_lv2", "equipment_core_rows", (40, 120, 445, 590)),
    ("14_equipment_rope_lv2", "equipment_bottom_stats", (40, 540, 445, 755)),
    ("15_protection_shield", "protection_depth_ruler", (480, 600, 960, 760)),
    ("16_comic_ch3_p3", "comic_ch3_p3", (40, 40, 1400, 770)),
    ("17_comic_ch4_finale_p3", "comic_ch4_p3", (40, 40, 1400, 770)),
    ("18_dock_launch_ready", "dock_launch_panel", (60, 110, 1380, 760)),
    ("20_story_ending_liftoff", "ending_liftoff", (40, 40, 1400, 770)),
    ("21_story_clear_credits", "credits_chef_meadow", (40, 40, 1400, 770)),
    ("21_story_clear_credits", "credits_header_toast_collision", (420, 10, 1020, 140)),
]


def audit_story_visuals(shots_dir: Path, milestones: list, threshold: float = 0.80) -> dict:
    """Run pixel anomaly checks (blank/black, magenta leaks) + trained Visual MLP on Story Clear shots."""
    pixel_findings = []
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
    return m.group(1) if m else "dev"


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
        label = f"{m['tag']}: {m.get('caption', '')}"[:46]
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
        "timeout", "300",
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

    akrep_path = run_dir / f"StoryClear-v{ver}.akrep"
    godot_log = run_dir / "godot_story_clear.log"
    verify_log = run_dir / "godot_verify_replay.log"

    print(f"[story-clear] Starting fresh Story Clear playthrough + native in-game .akrep recording ({run_id})", flush=True)
    t0 = time.time()

    env = os.environ.copy()
    env["XDG_DATA_HOME"] = str(save_dir)
    env["STORY_CLEAR_OUT"] = str(run_dir)
    env.pop("ABYSSAL_SKIP_INTRO", None)

    godot_cmd = [
        "timeout", "480",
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
    milestones = events.get("milestones", [])
    sheet_path = run_dir / "story_clear_milestones.png"
    build_milestone_sheet(milestones, sheet_path)
    visual_audit = audit_story_visuals(run_dir / "shots", milestones)

    akrep_ok = akrep_path.is_file() and akrep_path.stat().st_size > 200
    akrep_kb = round(akrep_path.stat().st_size / 1024.0, 1) if akrep_path.is_file() else 0.0

    playback_ok, playback_detail = (False, "missing .akrep")
    if akrep_ok:
        print(f"[story-clear] Verifying deterministic in-game playback of {akrep_path.name} ({akrep_kb} KB)...", flush=True)
        playback_ok, playback_detail = verify_akrep_playback(akrep_path, verify_log)

    elapsed = round(time.time() - t0, 1)
    passed = (
        exit_code == 0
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
        f"# 深渊厨房新玩家故事模式完整通关与游戏内录像报告 ({run_id})",
        "",
        f"- **最终判定**: **{'PASS' if passed else 'FAIL'}**",
        f"- **游戏版本**: `v{ver}`",
        f"- **通关状态**: `story_cleared = {summary['story_cleared']}`",
        f"- **检查项**: {summary['passed_checks']} / {summary['total_checks']} 通过（失败 {summary['failed_checks']}）",
        f"- **Godot 日志异常**: {script_errors} SCRIPT ERROR / {other_errors} ERROR",
        f"- **触发剧情漫画**: `{', '.join(summary['comics_seen'])}`",
        f"- **最终牵引绳等级**: Lv{summary['rope_level']}",
        f"- **视觉模型全流程审计**: 已审查 {visual_audit['frames_checked']} 帧里程碑截图 · 像素异常 {len(visual_audit['pixel_findings'])} 条 · 视觉小模型 (acc=`{visual_audit['mlp_train_accuracy']}`) 评分 {visual_audit['mlp_scored']} 个 ROI，预警 **{len(visual_audit['mlp_flagged'])}** 个",
        f"- **游戏内录像文件 (`.akrep`)**: `{akrep_path}`（**{akrep_kb} KB**，放入 `Replays/` 后可直接在游戏标题页「录像舱」内播放与跳章）",
        f"- **游戏内录像确定性回放校验 (`--verify-replay`)**: **{'PASS' if playback_ok else 'FAIL'}** (`{playback_detail}`)",
        f"- **通关里程碑接触表**: `{sheet_path}`",
        "",
        "## 视觉模型审计明细",
    ]
    if visual_audit["pixel_findings"]:
        for pf in visual_audit["pixel_findings"]:
            lines.append(f"- ❌ 像素异常 `{pf['shot']}` ({pf['type']}): {pf['detail']}")
    else:
        lines.append("- ✅ 全流程里程碑画面无黑屏/空白帧、无洋红抠图残留。")
    if visual_audit["mlp_flagged"]:
        for fl in visual_audit["mlp_flagged"]:
            lines.append(f"- ⚠️ 视觉小模型预警 `{fl['shot']}` / `{fl['roi']}` (defect_prob=`{fl['defect_prob']}`)")
    else:
        lines.append(f"- ✅ 视觉小模型全部 {visual_audit['mlp_scored']} 个剧情里程碑 ROI 低于瑕疵阈值 (0.80)。")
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
          f"({summary['passed_checks']}/{summary['total_checks']} checks, akrep={akrep_kb}KB, verify={playback_ok})", flush=True)
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())

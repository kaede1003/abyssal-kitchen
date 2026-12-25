#!/usr/bin/env python3
"""Full-Coverage Automated Playtest Runner & Visual/Logic Auditor for Abyssal Kitchen.

Executes:
  1. Real OpenGL3 player-driven full playtest (tests/full_playtest.tscn) in Xvfb
     with isolated XDG_DATA_HOME (covers Title, Settings, Credits, Wardrobe, Backpack,
     Workshop, Warehouse Sell, Weapon Gem Sockets, Protection, Hangar, Explore/Journal,
     Camp, Dive exploration/manual dig/lateral reach/combat/HUD, Night Diner + Guard VFX,
     UI geometry overlap/overflow auditor, economy/gating/balance exploit checks).
  2. Real OS-level xdotool keyboard/focus smoke (tools/xsmoke.sh).
  3. Automated pixel visual auditing:
     - Blank / black frame detection
     - Magenta chroma-key art leak detection
     - Motion delta verification (hangar birds, camp walk, rain, diner cooking)
     - Labeled Visual QA contact sheets for rapid human/AI inspection
  4. Godot runtime log audit (SCRIPT ERROR / Parse Error / ERROR / crash).
  5. Outputs structured report.json + Chinese report.md under artifacts/playtest/<run_id>/.
"""

import json
import os
import re
import shutil
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

REPO = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT", "/tmp/godot/Godot_v4.7.2-stable_linux.x86_64")
BASE_OUT = REPO / "artifacts" / "playtest"


def git_info() -> dict:
    def _cmd(args):
        try:
            return subprocess.check_output(args, cwd=REPO, text=True, stderr=subprocess.DEVNULL).strip()
        except Exception:
            return "unknown"
    return {
        "branch": _cmd(["git", "branch", "--show-current"]),
        "commit": _cmd(["git", "rev-parse", "--short", "HEAD"]),
        "dirty": bool(_cmd(["git", "status", "--porcelain"])),
    }


def analyze_shots(shots_dir: Path, manifest: list, run_dir: Path) -> dict:
    visual_checks = []
    pixel_findings = []

    def rec(ok: bool, label: str, detail: str = ""):
        visual_checks.append({"category": "visual_pixel", "passed": ok, "label": label, "detail": detail})
        if not ok:
            pixel_findings.append({"label": label, "detail": detail})

    loaded = {}
    blank_count = 0
    magenta_leaks = 0

    for item in manifest:
        tag = item["tag"]
        p = Path(item["path"])
        if not p.exists():
            rec(False, f"Screenshot exists: {tag}", "missing file")
            continue
        arr = np.asarray(Image.open(p).convert("RGB"))
        loaded[tag] = arr
        mean_lum = float(arr.mean())
        std_lum = float(arr.std())
        if mean_lum < 4.0 or std_lum < 2.0:
            blank_count += 1
            pixel_findings.append({"label": f"Blank/black frame: {tag}", "detail": f"mean={mean_lum:.1f}, std={std_lum:.1f}"})

        # Detect stray unkeyed pure magenta pixels (R>225, G<35, B>225)
        r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
        mag = int(((r > 225) & (g < 35) & (b > 225)).sum())
        if mag > 40:
            magenta_leaks += 1
            pixel_findings.append({"label": f"Chroma-key magenta leak: {tag}", "detail": f"{mag} pure-magenta pixels"})

    rec(blank_count == 0, f"Zero blank/black screenshots across {len(loaded)} frames", f"blank={blank_count}")
    rec(magenta_leaks == 0, f"Zero chroma-key magenta leaks across {len(loaded)} frames", f"leaks={magenta_leaks}")

    # Motion-alive frame-pair checks (ROI diff)
    motion_pairs = [
        ("23_hangar_birds_f0", "24_hangar_birds_f1", (30, 96, 974, 420), "Hangar sky birds visibly animate across frames", 0.08),
        ("08_camp_rain_f0", "09_camp_rain_f1", (40, 140, 1400, 620), "Camp rain streaks visibly fall across frames", 0.30),
        ("05_camp_idle", "06_camp_walk_right", (180, 420, 1260, 660), "Camp chef visibly moves on screen when holding D", 0.50),
        ("34_diner_cook_f0", "35_diner_cook_f1", (360, 200, 1020, 560), "Night Diner chef/sous-chef/guests visibly animate", 0.35),
    ]
    for a_tag, b_tag, box, desc, thresh in motion_pairs:
        if a_tag in loaded and b_tag in loaded:
            x0, y0, x1, y1 = box
            a = loaded[a_tag][y0:y1, x0:x1].astype(np.float32)
            b = loaded[b_tag][y0:y1, x0:x1].astype(np.float32)
            diff = float(np.abs(a - b).mean())
            rec(diff >= thresh, desc, f"mean_roi_diff={diff:.3f} (min {thresh})")

    # Build 3 labeled Visual QA Contact Sheets
    def build_sheet(tags: list, out_name: str, cols: int = 3, thumb_w: int = 460, thumb_h: int = 259):
        present = [t for t in tags if t in loaded]
        if not present:
            return None
        rows = (len(present) + cols - 1) // cols
        pad = 12
        hdr = 26
        W = cols * (thumb_w + pad) + pad
        H = rows * (thumb_h + hdr + pad) + pad
        sheet = Image.new("RGB", (W, H), (14, 20, 32))
        dr = ImageDraw.Draw(sheet)
        for idx, tag in enumerate(present):
            r_i, c_i = divmod(idx, cols)
            x = pad + c_i * (thumb_w + pad)
            y = pad + r_i * (thumb_h + hdr + pad)
            im = Image.fromarray(loaded[tag]).resize((thumb_w, thumb_h), Image.LANCZOS)
            sheet.paste(im, (x, y + hdr))
            dr.rectangle([x, y, x + thumb_w, y + hdr - 2], fill=(24, 38, 58))
            dr.text((x + 8, y + 6), tag, fill=(240, 224, 178))
        out_p = run_dir / out_name
        sheet.save(out_p, quality=92)
        return str(out_p)

    outer_tags = [
        "01_title", "02_settings", "03_credits",
        "04b_story_comic", "04c_tutorial_mask", "10_camp_npc_dialog",
        "11_pause_menu", "12_equipment_gear", "13_wardrobe_default",
        "13b_wardrobe_styled", "14_backpack", "15_workshop_gear",
        "16_workshop_diner", "17_workshop_warehouse", "18_workshop_dock",
        "19_workshop_log", "20_equipment_gem_slots", "21_gem_picker_popover",
        "22_protection_shop", "23_hangar_birds_f0", "25_hangar_takeoff",
        "26_explore_hub", "26c_research_board", "27_journey_log", "27b_chapter_book",
        "31_dive_map", "32_dive_guide", "33_dive_achievements",
    ]
    gameplay_tags = [
        "05_camp_idle", "06_camp_walk_right", "07_camp_jump",
        "08_camp_rain_f0", "27c_dive_loader", "28_dive_start",
        "29_dive_digging", "30_dive_combat", "34_diner_cook_f0", "36_diner_guard_hit_vfx",
    ]

    sheets = {}
    s1 = build_sheet(outer_tags[:12], "qa_sheet_1a_outer_ui.png", cols=3)
    if s1: sheets["outer_ui_1"] = s1
    s1b = build_sheet(outer_tags[12:], "qa_sheet_1b_outer_ui.png", cols=3)
    if s1b: sheets["outer_ui_2"] = s1b
    s2 = build_sheet(gameplay_tags, "qa_sheet_2_gameplay_hud.png", cols=3)
    if s2: sheets["gameplay_hud"] = s2

    # Sheet 3: Zoomed diner chef + sous-chef + guard hit + hangar bird motion crop
    if "36_diner_guard_hit_vfx" in loaded:
        d = Image.fromarray(loaded["36_diner_guard_hit_vfx"])
        z_chef = d.crop((500, 310, 710, 455)).resize((420, 290), Image.NEAREST)
        z_sous = d.crop((635, 315, 855, 455)).resize((440, 280), Image.NEAREST)
        z_grd = d.crop((410, 325, 740, 540)).resize((660, 430), Image.NEAREST)
        zoom = Image.new("RGB", (1140, 750), (14, 20, 32))
        dr = ImageDraw.Draw(zoom)
        dr.text((12, 6), "Diner Chef 2x", fill=(255, 224, 150))
        zoom.paste(z_chef, (10, 26))
        dr.text((450, 6), "Diner Sous-Chef 2x", fill=(255, 224, 150))
        zoom.paste(z_sous, (450, 26))
        dr.text((12, 326), "Guard Strike & Guest Hit Reaction 2x", fill=(255, 224, 150))
        zoom.paste(z_grd, (10, 346))
        if "23_hangar_birds_f0" in loaded and "24_hangar_birds_f1" in loaded:
            b0 = Image.fromarray(loaded["23_hangar_birds_f0"]).crop((100, 120, 520, 300))
            b1 = Image.fromarray(loaded["24_hangar_birds_f1"]).crop((100, 120, 520, 300))
            dr.text((690, 326), "Hangar Birds Frame 0 vs Frame 1", fill=(255, 224, 150))
            zoom.paste(b0, (690, 346))
            zoom.paste(b1, (690, 536))
        zp = run_dir / "qa_sheet_3_diner_and_birds_zoom.png"
        zoom.save(zp)
        sheets["diner_birds_zoom"] = str(zp)

    rig_p = shots_dir / "37_rig_audit_sheet.png"
    if rig_p.exists():
        sheets["rig_audit_sheet"] = str(rig_p)

    ms_p = shots_dir / "38_monster_shop_audit_sheet.png"
    if ms_p.exists():
        sheets["monster_shop_audit_sheet"] = str(ms_p)

    exp_p = shots_dir / "39_v32_expansion_audit_sheet.png"
    if exp_p.exists():
        exp_copy = run_dir / "playtest_qa_6_expansion.png"
        shutil.copy2(exp_p, exp_copy)
        sheets["v32_expansion_audit_sheet"] = str(exp_p)
        sheets["playtest_qa_6_expansion"] = str(exp_copy)

    return {"checks": visual_checks, "findings": pixel_findings, "sheets": sheets}


def parse_godot_log(log_path: Path) -> dict:
    txt = log_path.read_text(encoding="utf-8", errors="replace") if log_path.exists() else ""
    script_errors = []
    other_errors = []
    for ln in txt.splitlines():
        s = ln.strip()
        if "SCRIPT ERROR" in s or "Parse Error" in s or "Assertion failed" in s:
            script_errors.append(s)
        elif s.startswith("ERROR:") and "no resource loaders" not in s.lower():
            other_errors.append(s)
    return {
        "script_errors": script_errors,
        "other_errors": other_errors,
        "clean": len(script_errors) == 0 and len(other_errors) == 0,
    }


def run_xsmoke(run_dir: Path) -> dict:
    xs_dir = run_dir / "xsmoke"
    steps = (
        "wait:2000 key:Return wait:1200 key:Return wait:1200 key:Return "
        "wait:1200 key:Return wait:3000 shot:01_camp_start key:d:1000 shot:02_camp_right "
        "key:a:1000 shot:03_camp_left key:space:120 wait:150 shot:04_camp_jump"
    )
    env = os.environ.copy()
    env["GODOT"] = GODOT
    env["XSMOKE_DISPLAY"] = str(95)
    t0 = time.time()
    proc = subprocess.run(
        ["timeout", "120", "bash", str(REPO / "tools" / "xsmoke.sh"), str(xs_dir), steps],
        cwd=REPO,
        env=env,
        capture_output=True,
        text=True,
    )
    elapsed = round(time.time() - t0, 1)
    log_audit = parse_godot_log(xs_dir / "game.log")
    # Verify camp walked visibly via OS xdotool key presses
    moved = False
    p0 = xs_dir / "01_camp_start.png"
    p1 = xs_dir / "02_camp_right.png"
    diff_val = 0.0
    if p0.exists() and p1.exists():
        a = np.asarray(Image.open(p0).convert("RGB"))[420:660, 180:1260].astype(np.float32)
        b = np.asarray(Image.open(p1).convert("RGB"))[420:660, 180:1260].astype(np.float32)
        diff_val = float(np.abs(a - b).mean())
        moved = diff_val > 0.4
    return {
        "exit_code": proc.returncode,
        "elapsed_seconds": elapsed,
        "log_clean": log_audit["clean"],
        "script_errors": log_audit["script_errors"],
        "moved_on_screen": moved,
        "roi_diff": round(diff_val, 3),
        "passed": proc.returncode == 0 and log_audit["clean"] and moved,
    }


RULES_FILE = Path(__file__).resolve().parent / "rules.json"


def _eval_pattern_spec(repo_root: Path, rel: str, spec: dict) -> list:
    fpath = repo_root / rel
    if not fpath.exists():
        return [f"missing file: {rel}"]
    txt = fpath.read_text(encoding="utf-8", errors="replace")
    errs = []
    if "must_contain" in spec and spec["must_contain"] not in txt:
        errs.append(f"{rel}: missing {spec['must_contain']!r}")
    if "must_not_contain" in spec and spec["must_not_contain"] in txt:
        errs.append(f"{rel}: forbidden {spec['must_not_contain']!r} found")
    if "regex_must_contain" in spec and not re.search(spec["regex_must_contain"], txt, re.MULTILINE):
        errs.append(f"{rel}: regex missing {spec['regex_must_contain']!r}")
    if "regex_must_not_contain" in spec and re.search(spec["regex_must_not_contain"], txt, re.MULTILINE):
        errs.append(f"{rel}: regex forbidden {spec['regex_must_not_contain']!r} found")
    return errs


def evaluate_acceptance_rules(repo_root: Path, rules_path: Path = RULES_FILE) -> list:
    """Evaluate all data-driven code_pattern regression rules in rules.json."""
    checks = []
    if not rules_path.exists():
        return checks
    reg = json.loads(rules_path.read_text(encoding="utf-8"))
    for rule in reg.get("rules", []):
        if rule.get("check_type") != "code_pattern":
            continue
        rid = rule.get("id", "R?")
        rel = rule.get("file", "")
        targets = list(rule.get("files", []))
        if rel and rel not in targets:
            targets.insert(0, rel)
        errs = []
        for t_rel in targets:
            errs.extend(_eval_pattern_spec(repo_root, t_rel, rule))
        for fc in rule.get("file_checks", []):
            fc_rel = fc.get("file", "")
            if fc_rel:
                errs.extend(_eval_pattern_spec(repo_root, fc_rel, fc))
        checked_label = ", ".join(targets) if len(targets) <= 2 else f"{targets[0]} (+{len(targets)-1} files)"
        if rule.get("file_checks"):
            extra_n = len(rule["file_checks"])
            checked_label = f"{checked_label} + {extra_n} file_check(s)"
        checks.append({
            "stage": "acceptance_rules",
            "category": rule.get("category", "rule"),
            "passed": len(errs) == 0,
            "label": f"[{rid}] {rule.get('title', rel)}",
            "detail": "; ".join(errs) if errs else f"ok ({checked_label})",
        })
    return checks


def run_ml_visual_audit(shots_dir: Path) -> dict:
    """Run the trained lightweight visual-defect MLP over monitored screen ROIs."""
    try:
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import defect_learner  # type: ignore
        return defect_learner.score_shots(shots_dir, threshold=0.80)
    except Exception as exc:
        return {"model_ready": False, "error": str(exc), "scored": 0, "flagged": [], "scores": []}


def write_markdown_report(report: dict, out_path: Path) -> None:
    lines = []
    g = report["git"]
    s = report["summary"]
    status_emoji = "PASS" if s["overall_passed"] else "FAIL"
    lines.append(f"# 深渊厨房全量自动化跑测报告 ({report['run_id']})\n")
    lines.append(f"- **状态**: **{status_emoji}**")
    lines.append(f"- **时间**: {report['timestamp_utc']}")
    lines.append(f"- **分支 / 提交**: `{g['branch']}` @ `{g['commit']}`{' (dirty)' if g['dirty'] else ''}")
    lines.append(f"- **游戏版本**: `{report['game_version']}`")
    lines.append(f"- **总耗时**: {report['total_elapsed_seconds']}s")
    lines.append(f"- **总检查项**: {s['total_checks']}（通过 {s['passed_checks']}，失败 {s['failed_checks']}）")
    lines.append(f"- **Godot 运行日志异常**: {s['godot_script_errors']} 个 SCRIPT ERROR，{s['godot_other_errors']} 个 ERROR")
    lines.append(f"- **UI 几何/布局审计发现**: {s['ui_findings_count']} 条")
    lines.append(f"- **画面像素审计异常**: {s['pixel_findings_count']} 条")
    lines.append(f"- **游戏逻辑/防刷/权限审计异常**: {s['logic_findings_count']} 条")
    lines.append(f"- **可扩展验收规则回归**: {s.get('acceptance_rules_passed', 0)}/{s.get('acceptance_rules_total', 0)} 通过")
    ml = report.get("ml_visual_audit", {})
    lines.append(f"- **缺陷学习小模型视觉审计**: {'已启用' if ml.get('model_ready') else '未训练'}（评分 {ml.get('scored', 0)} 个 ROI，预警 {len(ml.get('flagged', []))} 个）")
    lines.append(f"- **OS 级 X11 真键鼠冒烟**: {'PASS' if report['xsmoke']['passed'] else 'FAIL'} (roi_diff={report['xsmoke']['roi_diff']})\n")

    lines.append("## 1. 稳定性与性能监控")
    stab = report.get("stability", {})
    lines.append(f"- 渲染总帧数: {stab.get('total_frames', 0)}")
    lines.append(f"- 最大帧耗时: {stab.get('max_frame_dt', 0)}s")
    lines.append(f"- 卡顿帧 (>120ms): {stab.get('slow_frames_gt_120ms', 0)}")
    if report["godot_log"]["script_errors"] or report["godot_log"]["other_errors"]:
        lines.append("\n### Godot 运行错误")
        for e in (report["godot_log"]["script_errors"] + report["godot_log"]["other_errors"])[:20]:
            lines.append(f"- `{e}`")
    lines.append("")

    failed_items = [c for c in report["all_checks"] if not c["passed"]]
    lines.append("## 2. 失败项明细")
    if not failed_items:
        lines.append("- 无失败项，全部自动化检查通过！\n")
    else:
        for c in failed_items:
            lines.append(f"- **[{c.get('category','?')}]** `{c.get('stage','')}` — {c['label']} ({c.get('detail','')})")
        lines.append("")

    lines.append("## 3. UI 布局与遮挡/溢出审计发现")
    if not report["ui_findings"]:
        lines.append("- 未检测到离屏按钮、按钮重叠或文本溢出！\n")
    else:
        for f in report["ui_findings"][:40]:
            lines.append(f"- `{f.get('tag')}` **{f.get('kind')}**: `{json.dumps(f, ensure_ascii=False)}`")
        lines.append("")

    lines.append("## 4. 画面像素审计与人工/AI 目检联络图")
    if not report["visual"]["findings"]:
        lines.append("- 未检测到黑屏/空白帧、洋红抠图残留或冻结动画。\n")
    else:
        for f in report["visual"]["findings"]:
            lines.append(f"- **{f['label']}**: {f['detail']}")
        lines.append("")
    for name, path in report["visual"]["sheets"].items():
        lines.append(f"- `{name}`: `{path}`")
    lines.append("")

    lines.append("## 5. 可扩展验收规则与缺陷学习小模型 (ML Visual QA)")
    if ml.get("model_ready"):
        lines.append(f"- 视觉小模型训练准确率: `{ml.get('train_accuracy', 0)}` | 监测 ROI 数: `{ml.get('scored', 0)}`")
        if ml.get("flagged"):
            for item in ml["flagged"]:
                lines.append(f"- **疑似瑕疵预警**: `{item['shot']}` / `{item['roi']}` (defect_prob=`{item['defect_prob']}`)")
        else:
            lines.append("- 所有监测界面 ROI 瑕疵概率均低于阈值 (0.80)，视觉回归洁净。")
    else:
        lines.append(f"- 小模型尚未就绪: `{ml.get('error', 'not trained')}`")
    lines.append("")

    lines.append("## 6. 全系统检查清单（按阶段）")
    by_stage = {}
    for c in report["all_checks"]:
        st = c.get("stage", "visual_pixel")
        by_stage.setdefault(st, []).append(c)
    for st, items in by_stage.items():
        p_cnt = sum(1 for x in items if x["passed"])
        lines.append(f"- **{st}**: {p_cnt}/{len(items)} 通过")

    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> int:
    t0 = time.time()
    run_id = datetime.now(timezone.utc).strftime("run_%Y%m%d_%H%M%S")
    run_dir = BASE_OUT / run_id
    run_dir.mkdir(parents=True, exist_ok=True)
    xdg_data = run_dir / "xdg_data"
    xdg_data.mkdir(parents=True, exist_ok=True)

    print(f"[playtest] Starting full automated playtest: {run_id}")
    print(f"[playtest] Output dir: {run_dir}")

    env = os.environ.copy()
    env["PLAYTEST_OUT"] = str(run_dir)
    env["XDG_DATA_HOME"] = str(xdg_data)

    godot_log = run_dir / "godot_playtest.log"
    cmd = [
        "timeout", "480",
        "xvfb-run", "-a", "-s", "-screen 0 1440x810x24",
        GODOT, "--path", str(REPO),
        "--rendering-driver", "opengl3",
        "--windowed", "--resolution", "1440x810",
        "--audio-driver", "Dummy",
        "res://tests/full_playtest.tscn",
    ]
    with godot_log.open("w", encoding="utf-8") as lf:
        proc = subprocess.run(cmd, cwd=REPO, env=env, stdout=lf, stderr=subprocess.STDOUT)

    log_audit = parse_godot_log(godot_log)
    events_path = run_dir / "playtest_events.json"
    if events_path.exists():
        ev = json.loads(events_path.read_text(encoding="utf-8"))
    else:
        ev = {
            "version": "unknown",
            "elapsed_seconds": 0.0,
            "total_checks": 0,
            "failed_checks": 1,
            "checks": [{"stage": "boot", "category": "stability", "passed": False, "label": "Playtest finished and wrote events JSON", "detail": f"exit_code={proc.returncode}"}],
            "ui_findings": [],
            "logic_findings": [],
            "stability": {},
            "shots": [],
        }

    visual = analyze_shots(run_dir / "shots", ev.get("shots", []), run_dir)
    xsmoke = run_xsmoke(run_dir)
    rule_checks = evaluate_acceptance_rules(REPO, RULES_FILE)
    ml_visual = run_ml_visual_audit(run_dir / "shots")
    ml_severe = [x for x in ml_visual.get("flagged", []) if x.get("defect_prob", 0.0) >= 0.92]

    all_checks = list(ev.get("checks", [])) + list(visual["checks"]) + list(rule_checks)
    if ml_visual.get("model_ready"):
        all_checks.append({
            "stage": "ml_visual_qa",
            "category": "visual_ml",
            "passed": len(ml_severe) == 0,
            "label": f"Trained Visual Defect MLP audit across {ml_visual.get('scored', 0)} monitored UI/render ROIs",
            "detail": f"flagged>=0.80: {len(ml_visual.get('flagged', []))}, severe>=0.92: {len(ml_severe)}",
        })
    all_checks.append({
        "stage": "os_xsmoke",
        "category": "stability",
        "passed": xsmoke["passed"],
        "label": "OS-level X11 xdotool real-window keyboard & focus smoke",
        "detail": f"rc={xsmoke['exit_code']}, clean={xsmoke['log_clean']}, diff={xsmoke['roi_diff']}",
    })
    all_checks.append({
        "stage": "runtime_log",
        "category": "stability",
        "passed": log_audit["clean"] and proc.returncode == 0,
        "label": "Zero Godot SCRIPT ERROR / Parse Error / crash during full playtest",
        "detail": f"rc={proc.returncode}, script_err={len(log_audit['script_errors'])}, err={len(log_audit['other_errors'])}",
    })

    passed_n = sum(1 for c in all_checks if c["passed"])
    failed_n = len(all_checks) - passed_n
    overall_passed = (failed_n == 0)

    report = {
        "run_id": run_id,
        "timestamp_utc": datetime.now(timezone.utc).isoformat(),
        "git": git_info(),
        "game_version": ev.get("version", "unknown"),
        "total_elapsed_seconds": round(time.time() - t0, 1),
        "godot_exit_code": proc.returncode,
        "summary": {
            "overall_passed": overall_passed,
            "total_checks": len(all_checks),
            "passed_checks": passed_n,
            "failed_checks": failed_n,
            "godot_script_errors": len(log_audit["script_errors"]),
            "godot_other_errors": len(log_audit["other_errors"]),
            "ui_findings_count": len(ev.get("ui_findings", [])),
            "pixel_findings_count": len(visual["findings"]),
            "logic_findings_count": len(ev.get("logic_findings", [])),
            "acceptance_rules_total": len(rule_checks),
            "acceptance_rules_passed": sum(1 for c in rule_checks if c["passed"]),
            "ml_visual_flagged_count": len(ml_visual.get("flagged", [])),
        },
        "stability": ev.get("stability", {}),
        "godot_log": log_audit,
        "xsmoke": xsmoke,
        "ui_findings": ev.get("ui_findings", []),
        "logic_findings": ev.get("logic_findings", []),
        "visual": visual,
        "ml_visual_audit": ml_visual,
        "all_checks": all_checks,
    }

    (run_dir / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    write_markdown_report(report, run_dir / "report.md")

    latest = BASE_OUT / "latest"
    if latest.is_symlink() or latest.exists():
        latest.unlink()
    latest.symlink_to(run_dir.name)

    hist = BASE_OUT / "history.jsonl"
    with hist.open("a", encoding="utf-8") as hf:
        hf.write(json.dumps({
            "run_id": run_id,
            "timestamp_utc": report["timestamp_utc"],
            "commit": report["git"]["commit"],
            "overall_passed": overall_passed,
            "passed": passed_n,
            "failed": failed_n,
            "ui_findings": report["summary"]["ui_findings_count"],
            "report_md": str(run_dir / "report.md"),
        }, ensure_ascii=False) + "\n")

    print(f"[playtest] DONE {run_id}: {'PASS' if overall_passed else 'FAIL'} ({passed_n}/{len(all_checks)} checks, {report['summary']['ui_findings_count']} UI findings)")
    print(f"[playtest] Report: {run_dir / 'report.md'}")
    return 0 if overall_passed else 1


if __name__ == "__main__":
    sys.exit(main())

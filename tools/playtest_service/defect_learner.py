#!/usr/bin/env python3
"""Lightweight Trainable Visual-Defect & Product-Fix Mini-Model for Abyssal Kitchen QA.

Two compact, zero-bloat local ML models trained purely with NumPy/SciPy + Pillow:
  1. Visual UI/Rendering Anomaly MLP (`defect_kb/visual_mlp.npz`):
     - Extracts a 24-dim visual feature vector from any UI/game ROI crop:
       luminance stats, edge crowding, border-edge truncation gradients (left/right/top/bottom),
       high-contrast overlap density, color saturation peaks, magenta chroma-key ratio,
       and horizontal/vertical text-line density.
     - Trained via L2-regularized 2-layer MLP (24 -> 16 -> 1) on real Before (buggy) vs
       After (clean) acceptance screenshot crops stored in `defect_kb/visual_samples.jsonl`.
     - Used automatically by `run_full_playtest.py` to score monitored screen ROIs and flag
       suspicious regressions for visual inspection.

  2. Product-Defect → Root-Cause & Fix-Pattern Recommender (`defect_kb/fix_recommender.json`):
     - Character 2-gram + word TF-IDF cosine classifier trained on `defect_kb/cases.jsonl`.
     - Given any new Chinese/English acceptance bug description from the user, predicts:
       defect category, likely source files, historical fix recipe, and starter rule template.

CLI:
  python3 defect_learner.py bootstrap-samples   # Extract Before/After ROI crops from existing playtest runs
  python3 defect_learner.py train               # Train both Visual MLP + Fix Recommender mini-models
  python3 defect_learner.py recommend "<issue>" # Predict root-cause & fix recipe for a new bug report
  python3 defect_learner.py score <shots_dir>   # Score monitored UI/gameplay ROIs in a playtest run
  python3 defect_learner.py add-case --category ... --symptom ... --screen ... --root-cause ... --files ... --fix ...
"""

import argparse
import json
import math
import re
import sys
from collections import Counter
from pathlib import Path

import numpy as np
from PIL import Image

SERVICE_DIR = Path(__file__).resolve().parent
REPO = SERVICE_DIR.parents[1]
KB_DIR = SERVICE_DIR / "defect_kb"
CASES_FILE = KB_DIR / "cases.jsonl"
SAMPLES_FILE = KB_DIR / "visual_samples.jsonl"
VISUAL_MODEL_FILE = KB_DIR / "visual_mlp.npz"
TEXT_MODEL_FILE = KB_DIR / "fix_recommender.json"
RULES_FILE = SERVICE_DIR / "rules.json"

# Monitored ROIs corresponding to high-risk UI/visual defect regions (x0, y0, x1, y1 in 1440x810)
MONITORED_ROIS = [
    ("23_hangar_birds_f0", "hangar_coin_header", (1120, 35, 1340, 92)),
    ("23_hangar_birds_f0", "hangar_weather_pill", (30, 100, 290, 175)),
    ("23_hangar_birds_f0", "hangar_cabin_seal", (1020, 484, 1386, 566)),
    ("15_workshop_gear", "workshop_weapon_row", (42, 465, 435, 550)),
    ("15_workshop_gear", "workshop_story_banners", (52, 245, 456, 765)),
    ("15_workshop_gear", "workshop_weapon_bars", (968, 190, 1380, 480)),
    ("16_workshop_diner", "workshop_diner_blueprint", (52, 175, 912, 765)),
    ("17_workshop_warehouse", "workshop_warehouse_grid", (60, 175, 900, 745)),
    ("18_workshop_dock", "workshop_dock_fuel", (640, 495, 1380, 590)),
    ("06_camp_walk_right", "celestial_dial_buttons", (630, 100, 810, 152)),
    ("06_camp_walk_right", "camp_npc_keycap", (1160, 460, 1290, 560)),
    ("12_equipment_gear", "equipment_bottom_stats", (45, 620, 445, 780)),
    ("22_protection_shop", "protection_depth_ruler", (420, 595, 920, 750)),
    ("26_explore_hub", "explore_hub_badges", (200, 210, 1240, 690)),
    ("14_backpack", "backpack_bottom_status", (230, 585, 530, 660)),
    ("03_credits", "credits_chef_meadow", (780, 440, 1140, 665)),
    ("31_dive_map", "dive_map_sidebar", (980, 135, 1340, 665)),
    ("27_journey_log", "journey_log_ruler", (105, 165, 360, 720)),
    ("50_v42_demo_title", "demo_title_badge_cta", (96, 220, 620, 740)),
    ("51_v42_demo_finale", "demo_finale_modal", (110, 50, 1330, 760)),
]


def extract_visual_features(arr: np.ndarray) -> np.ndarray:
    """Extract a deterministic 24-dim visual quality/defect descriptor from an RGB crop."""
    rgb = arr.astype(np.float32) / 255.0
    h, w, _ = rgb.shape
    gray = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]

    gx = np.abs(np.diff(gray, axis=1)) if w > 1 else np.zeros((h, 1), dtype=np.float32)
    gy = np.abs(np.diff(gray, axis=0)) if h > 1 else np.zeros((1, w), dtype=np.float32)
    grad_x_mean = float(gx.mean())
    grad_y_mean = float(gy.mean())
    edge_hi_x = float((gx > 0.18).mean())
    edge_hi_y = float((gy > 0.18).mean())

    # Border crowding / clipping signal: high edge energy right along the crop border strips
    bw = max(2, min(8, w // 12))
    bh = max(2, min(8, h // 12))
    border_l = float((gx[:, :bw] > 0.18).mean()) if gx.shape[1] >= bw else 0.0
    border_r = float((gx[:, -bw:] > 0.18).mean()) if gx.shape[1] >= bw else 0.0
    border_t = float((gy[:bh, :] > 0.18).mean()) if gy.shape[0] >= bh else 0.0
    border_b = float((gy[-bh:, :] > 0.18).mean()) if gy.shape[0] >= bh else 0.0

    # Color & saturation signals (overlap/glow/magenta leak/flatness)
    mx = rgb.max(axis=2)
    mn = rgb.min(axis=2)
    sat = np.where(mx > 1e-4, (mx - mn) / np.maximum(mx, 1e-4), 0.0)
    lum_mean = float(gray.mean())
    lum_std = float(gray.std())
    lum_p95 = float(np.percentile(gray, 95))
    lum_p05 = float(np.percentile(gray, 5))
    sat_mean = float(sat.mean())
    sat_hi = float((sat > 0.65).mean())

    # Bright gold/warm overlap density & cyan text density
    warm_hi = float(((rgb[..., 0] > 0.80) & (rgb[..., 1] > 0.60) & (rgb[..., 2] < 0.45)).mean())
    cyan_hi = float(((rgb[..., 1] > 0.70) & (rgb[..., 2] > 0.70) & (rgb[..., 0] < 0.55)).mean())
    red_hi = float(((rgb[..., 0] > 0.78) & (rgb[..., 1] < 0.35) & (rgb[..., 2] < 0.35)).mean())
    magenta_hi = float(((rgb[..., 0] > 0.88) & (rgb[..., 1] < 0.15) & (rgb[..., 2] > 0.88)).mean())

    # Spatial 2x2 quadrant edge balance (detects cramped one-sided overlaps vs clean balance)
    mh, mw = max(1, h // 2), max(1, w // 2)
    q00 = float((gx[:mh, :mw] > 0.18).mean()) if gx[:mh, :mw].size else 0.0
    q01 = float((gx[:mh, mw:] > 0.18).mean()) if gx[:mh, mw:].size else 0.0
    q10 = float((gx[mh:, :mw] > 0.18).mean()) if gx[mh:, :mw].size else 0.0
    q11 = float((gx[mh:, mw:] > 0.18).mean()) if gx[mh:, mw:].size else 0.0

    # Peak local clutter (max edge density across 4x4 grid cells)
    cell_peaks = []
    for r in range(4):
        for c in range(4):
            y0, y1 = (r * gx.shape[0]) // 4, max(1, ((r + 1) * gx.shape[0]) // 4)
            x0, x1 = (c * gx.shape[1]) // 4, max(1, ((c + 1) * gx.shape[1]) // 4)
            sub = gx[y0:y1, x0:x1]
            if sub.size:
                cell_peaks.append(float((sub > 0.20).mean()))
    max_cell_clutter = max(cell_peaks) if cell_peaks else 0.0
    std_cell_clutter = float(np.std(cell_peaks)) if cell_peaks else 0.0

    return np.array([
        grad_x_mean, grad_y_mean, edge_hi_x, edge_hi_y,
        border_l, border_r, border_t, border_b,
        lum_mean, lum_std, lum_p95, lum_p05,
        sat_mean, sat_hi, warm_hi, cyan_hi,
        red_hi, magenta_hi, q00, q01,
        q10, q11, max_cell_clutter, std_cell_clutter,
    ], dtype=np.float32)


def _crop_features(img_path: Path, box: tuple) -> list:
    im = Image.open(img_path).convert("RGB")
    x0, y0, x1, y1 = box
    crop = np.asarray(im.crop((x0, y0, x1, y1)))
    return [round(float(v), 6) for v in extract_visual_features(crop)]


def bootstrap_samples() -> int:
    """Seed Before (defective) vs After (clean) visual feature samples from playtest history."""
    KB_DIR.mkdir(parents=True, exist_ok=True)
    playtest_dir = REPO / "artifacts" / "playtest"
    buggy_runs = [playtest_dir / "run_20261223_060859", playtest_dir / "run_20261223_061926"]
    clean_runs = [playtest_dir / "run_20261223_065212", playtest_dir / "run_20261223_065850"]

    samples = []
    # Pair known defective ROIs in buggy runs with their verified clean counterparts
    buggy_roi_tags = {
        ("23_hangar_birds_f0", "hangar_coin_header", "run_20261223_060859"): "coin_text_overlap",
        ("23_hangar_birds_f0", "hangar_weather_pill", "run_20261223_060859"): "pill_text_overflow",
        ("15_workshop_gear", "workshop_weapon_row", "run_20261223_060859"): "badge_title_overlap",
        ("12_equipment_gear", "equipment_bottom_stats", "run_20261223_060859"): "stat_truncation_and_raw_depth",
        ("22_protection_shop", "protection_depth_ruler", "run_20261223_060859"): "raw_tile_depth_ruler",
        ("22_protection_shop", "protection_depth_ruler", "run_20261223_061926"): "raw_tile_depth_ruler",
        ("26_explore_hub", "explore_hub_badges", "run_20261223_060859"): "pill_text_truncation",
        ("14_backpack", "backpack_bottom_status", "run_20261223_060859"): "label_collision",
        ("03_credits", "credits_chef_meadow", "run_20261223_060859"): "legacy_procedural_scarf",
        ("03_credits", "credits_chef_meadow", "run_20261223_061926"): "legacy_procedural_scarf",
        ("27_journey_log", "journey_log_ruler", "run_20261223_060859"): "old_160_depth_ruler",
        ("27_journey_log", "journey_log_ruler", "run_20261223_061926"): "old_160_depth_ruler",
    }

    for run_p in buggy_runs:
        if not run_p.exists():
            continue
        for shot_tag, roi_name, box in MONITORED_ROIS:
            key = (shot_tag, roi_name, run_p.name)
            p = run_p / "shots" / f"{shot_tag}.png"
            if key in buggy_roi_tags and p.exists():
                samples.append({
                    "run": run_p.name,
                    "shot": shot_tag,
                    "roi": roi_name,
                    "label": 1,
                    "defect_type": buggy_roi_tags[key],
                    "features": _crop_features(p, box),
                })

    for run_p in clean_runs:
        if not run_p.exists():
            continue
        for shot_tag, roi_name, box in MONITORED_ROIS:
            p = run_p / "shots" / f"{shot_tag}.png"
            if p.exists():
                samples.append({
                    "run": run_p.name,
                    "shot": shot_tag,
                    "roi": roi_name,
                    "label": 0,
                    "defect_type": "clean",
                    "features": _crop_features(p, box),
                })

    # Also add synthetic stress-augmented defective samples (magenta leaks & blank/black frames)
    rng = np.random.default_rng(42)
    for idx in range(6):
        fake_mag = np.full((64, 128, 3), 24, dtype=np.uint8)
        fake_mag[10:26, 20:42] = [250, 8, 250]
        samples.append({
            "run": "synthetic",
            "shot": f"synth_magenta_{idx}",
            "roi": "chroma_leak",
            "label": 1,
            "defect_type": "chroma_key_leak",
            "features": [round(float(v), 6) for v in extract_visual_features(fake_mag)],
        })
        fake_black = rng.integers(0, 4, size=(64, 128, 3), dtype=np.uint8)
        samples.append({
            "run": "synthetic",
            "shot": f"synth_blank_{idx}",
            "roi": "blank_frame",
            "label": 1,
            "defect_type": "blank_or_black",
            "features": [round(float(v), 6) for v in extract_visual_features(fake_black)],
        })

    with SAMPLES_FILE.open("w", encoding="utf-8") as fh:
        for s in samples:
            fh.write(json.dumps(s, ensure_ascii=False) + "\n")
    print(f"[defect_learner] Bootstrapped {len(samples)} labeled visual ROI samples -> {SAMPLES_FILE}")
    return len(samples)


def _sigmoid(z: np.ndarray) -> np.ndarray:
    return 1.0 / (1.0 + np.exp(-np.clip(z, -20.0, 20.0)))


def train_visual_mlp() -> dict:
    """Train a compact 2-layer L2-regularized MLP (24 -> 16 -> 1) on visual ROI samples."""
    if not SAMPLES_FILE.exists():
        bootstrap_samples()
    rows = [json.loads(ln) for ln in SAMPLES_FILE.read_text(encoding="utf-8").splitlines() if ln.strip()]
    X = np.array([r["features"] for r in rows], dtype=np.float32)
    y = np.array([[float(r["label"])] for r in rows], dtype=np.float32)

    mu = X.mean(axis=0)
    sigma = np.maximum(X.std(axis=0), 1e-4)
    Xn = (X - mu) / sigma

    # Class-balanced weights so clean vs defective contribute evenly
    pos_n = max(1.0, float(y.sum()))
    neg_n = max(1.0, float(len(y) - y.sum()))
    sample_w = np.where(y > 0.5, len(y) / (2.0 * pos_n), len(y) / (2.0 * neg_n)).astype(np.float32)

    rng = np.random.default_rng(2026)
    in_dim, hid_dim = Xn.shape[1], 24
    W1 = (rng.normal(0.0, 0.25, size=(in_dim, hid_dim))).astype(np.float32)
    b1 = np.zeros((1, hid_dim), dtype=np.float32)
    W2 = (rng.normal(0.0, 0.25, size=(hid_dim, 1))).astype(np.float32)
    b2 = np.zeros((1, 1), dtype=np.float32)

    lr = 0.08
    l2 = 0.008
    for _epoch in range(1400):
        z1 = Xn @ W1 + b1
        a1 = np.tanh(z1)
        z2 = a1 @ W2 + b2
        p = _sigmoid(z2)
        dz2 = ((p - y) * sample_w) / float(len(y))
        dW2 = a1.T @ dz2 + l2 * W2
        db2 = dz2.sum(axis=0, keepdims=True)
        da1 = dz2 @ W2.T
        dz1 = da1 * (1.0 - a1 * a1)
        dW1 = Xn.T @ dz1 + l2 * W1
        db1 = dz1.sum(axis=0, keepdims=True)
        W1 -= lr * dW1
        b1 -= lr * db1
        W2 -= lr * dW2
        b2 -= lr * db2

    preds = _sigmoid(np.tanh(Xn @ W1 + b1) @ W2 + b2)
    acc = float(((preds >= 0.5).astype(np.float32) == y).mean())
    np.savez(VISUAL_MODEL_FILE, mu=mu, sigma=sigma, W1=W1, b1=b1, W2=W2, b2=b2, train_acc=np.array([acc]))
    return {"samples": len(rows), "positives": int(pos_n), "negatives": int(neg_n), "train_accuracy": round(acc, 4)}


def _ngrams(text: str) -> list:
    s = re.sub(r"\s+", " ", text.lower()).strip()
    tokens = []
    # Word tokens for English/identifiers
    tokens.extend(re.findall(r"[a-z0-9_]{2,}", s))
    # Character 2-grams & 3-grams for Chinese + mixed descriptions
    compact = re.sub(r"\s+", "", s)
    for n in (2, 3):
        for i in range(max(0, len(compact) - n + 1)):
            tokens.append(compact[i : i + n])
    return tokens


def train_fix_recommender() -> dict:
    """Build TF-IDF cosine retrieval model over resolved product-defect cases."""
    cases = [json.loads(ln) for ln in CASES_FILE.read_text(encoding="utf-8").splitlines() if ln.strip()]
    docs = []
    df = Counter()
    for c in cases:
        blob = " ".join([
            c.get("category", ""),
            c.get("symptom", ""),
            c.get("screen", ""),
            c.get("root_cause", ""),
            " ".join(c.get("files", [])),
        ])
        tf = Counter(_ngrams(blob))
        docs.append((c, tf))
        for tok in tf:
            df[tok] += 1

    N = max(1, len(docs))
    idf = {tok: round(math.log((N + 1.0) / (cnt + 1.0)) + 1.0, 5) for tok, cnt in df.items()}
    indexed = []
    for c, tf in docs:
        vec = {tok: float(cnt) * idf[tok] for tok, cnt in tf.items()}
        norm = math.sqrt(sum(v * v for v in vec.values())) or 1.0
        indexed.append({"case": c, "vec": {k: round(v / norm, 5) for k, v in vec.items()}})

    payload = {"case_count": len(indexed), "idf": idf, "index": indexed}
    TEXT_MODEL_FILE.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    return {"cases": len(indexed), "vocab_size": len(idf)}


def load_monitored_rois() -> list:
    rois = list(MONITORED_ROIS)
    seen = {(s, r) for s, r, _ in rois}
    if RULES_FILE.exists():
        try:
            reg = json.loads(RULES_FILE.read_text(encoding="utf-8"))
            for rule in reg.get("rules", []):
                if rule.get("check_type") == "pixel_roi" and rule.get("shot") and rule.get("box"):
                    shot = str(rule["shot"])
                    roi = str(rule.get("roi") or rule.get("id", "custom_roi"))
                    box = tuple(int(v) for v in rule["box"])
                    if len(box) == 4 and (shot, roi) not in seen:
                        rois.append((shot, roi, box))
                        seen.add((shot, roi))
        except Exception:
            pass
    return rois


def score_shots(shots_dir: Path, threshold: float = 0.80) -> dict:
    """Score monitored ROIs in a playtest shots directory using the trained visual MLP."""
    if not VISUAL_MODEL_FILE.exists():
        return {"model_ready": False, "scored": 0, "flagged": [], "scores": []}
    m = np.load(VISUAL_MODEL_FILE)
    mu, sigma, W1, b1, W2, b2 = m["mu"], m["sigma"], m["W1"], m["b1"], m["W2"], m["b2"]

    scores = []
    flagged = []
    for shot_tag, roi_name, box in load_monitored_rois():
        p = shots_dir / f"{shot_tag}.png"
        if not p.exists():
            continue
        feat = np.array(_crop_features(p, box), dtype=np.float32)
        xn = (feat - mu) / sigma
        prob = float(_sigmoid(np.tanh(xn @ W1 + b1) @ W2 + b2).ravel()[0])
        entry = {"shot": shot_tag, "roi": roi_name, "defect_prob": round(prob, 4)}
        scores.append(entry)
        if prob >= threshold:
            flagged.append(entry)
    return {
        "model_ready": True,
        "train_accuracy": round(float(m["train_acc"][0]), 4),
        "scored": len(scores),
        "flagged": flagged,
        "scores": scores,
    }


def recommend_fix(query: str, top_k: int = 3) -> list:
    """Recommend root-cause pattern, target files, and fix recipe for a new bug report."""
    if not TEXT_MODEL_FILE.exists():
        train_fix_recommender()
    model = json.loads(TEXT_MODEL_FILE.read_text(encoding="utf-8"))
    idf = model["idf"]
    tf = Counter(_ngrams(query))
    qvec = {tok: float(cnt) * idf.get(tok, 1.0) for tok, cnt in tf.items() if tok in idf}
    qnorm = math.sqrt(sum(v * v for v in qvec.values())) or 1.0
    qvec = {k: v / qnorm for k, v in qvec.items()}

    scored = []
    for item in model["index"]:
        dvec = item["vec"]
        sim = sum(qvec[k] * dvec[k] for k in qvec if k in dvec)
        scored.append((sim, item["case"]))
    scored.sort(key=lambda x: x[0], reverse=True)
    return [{"score": round(s, 4), **c} for s, c in scored[:top_k]]


def _dedup_case_key(c: dict) -> tuple:
    return (
        str(c.get("category", "")).strip().lower(),
        str(c.get("screen", "")).strip().lower(),
        re.sub(r"\s+", " ", str(c.get("symptom", "")).strip().lower()),
    )


def _dedup_sample_key(s: dict) -> tuple:
    feats = tuple(round(float(v), 4) for v in s.get("features", []))
    return (
        str(s.get("shot", "")).strip(),
        str(s.get("roi", "")).strip(),
        int(s.get("label", 0)),
        str(s.get("defect_type", "")).strip(),
        feats,
    )


def merge_external_kb(source_path: Path, source_tag: str = "external") -> dict:
    """Merge cases.jsonl and visual_samples.jsonl from another session/project and retrain both models."""
    import tarfile
    import tempfile

    src_dir = source_path
    tmp_ctx = None
    if source_path.is_file() and (source_path.name.endswith(".tar.gz") or source_path.name.endswith(".tgz")):
        tmp_ctx = tempfile.TemporaryDirectory(prefix="defect_merge_")
        with tarfile.open(source_path, "r:gz") as tf:
            tf.extractall(tmp_ctx.name)
        root = Path(tmp_ctx.name)
        candidates = list(root.rglob("cases.jsonl")) + list(root.rglob("visual_samples.jsonl"))
        src_dir = candidates[0].parent if candidates else root
    elif (source_path / "defect_kb").is_dir():
        src_dir = source_path / "defect_kb"

    KB_DIR.mkdir(parents=True, exist_ok=True)
    existing_cases = (
        [json.loads(ln) for ln in CASES_FILE.read_text(encoding="utf-8").splitlines() if ln.strip()]
        if CASES_FILE.exists() else []
    )
    seen_cases = {_dedup_case_key(c) for c in existing_cases}
    cases_added = 0
    ext_cases_file = src_dir / "cases.jsonl"
    if ext_cases_file.exists():
        for ln in ext_cases_file.read_text(encoding="utf-8").splitlines():
            if not ln.strip():
                continue
            rec = json.loads(ln)
            key = _dedup_case_key(rec)
            if key in seen_cases:
                continue
            seen_cases.add(key)
            rec = dict(rec)
            rec["id"] = f"C{len(existing_cases) + 1:03d}"
            if not rec.get("source"):
                rec["source"] = source_tag
            existing_cases.append(rec)
            cases_added += 1
        with CASES_FILE.open("w", encoding="utf-8") as fh:
            for c in existing_cases:
                fh.write(json.dumps(c, ensure_ascii=False) + "\n")

    existing_samples = (
        [json.loads(ln) for ln in SAMPLES_FILE.read_text(encoding="utf-8").splitlines() if ln.strip()]
        if SAMPLES_FILE.exists() else []
    )
    seen_samples = {_dedup_sample_key(s) for s in existing_samples}
    samples_added = 0
    ext_samples_file = src_dir / "visual_samples.jsonl"
    if ext_samples_file.exists():
        for ln in ext_samples_file.read_text(encoding="utf-8").splitlines():
            if not ln.strip():
                continue
            rec = json.loads(ln)
            if len(rec.get("features", [])) != 24:
                continue
            key = _dedup_sample_key(rec)
            if key in seen_samples:
                continue
            seen_samples.add(key)
            rec = dict(rec)
            if not rec.get("source"):
                rec["source"] = source_tag
            existing_samples.append(rec)
            samples_added += 1
        with SAMPLES_FILE.open("w", encoding="utf-8") as fh:
            for s in existing_samples:
                fh.write(json.dumps(s, ensure_ascii=False) + "\n")

    if tmp_ctx is not None:
        tmp_ctx.cleanup()

    v = train_visual_mlp()
    t = train_fix_recommender()
    return {
        "source": str(source_path),
        "source_tag": source_tag,
        "cases_added": cases_added,
        "cases_total": len(existing_cases),
        "visual_samples_added": samples_added,
        "visual_samples_total": len(existing_samples),
        "visual_mlp": v,
        "fix_recommender": t,
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Abyssal Kitchen QA Defect Mini-Model CLI")
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("bootstrap-samples")
    sub.add_parser("train")
    mg = sub.add_parser("merge")
    mg.add_argument("source", type=Path, help="External defect_kb dir or .tar.gz bundle")
    mg.add_argument("--source-tag", default="abyssal-kitchen-v0.34.0")
    sc = sub.add_parser("score")
    sc.add_argument("shots_dir", type=Path)
    sc.add_argument("--threshold", type=float, default=0.80)
    rc = sub.add_parser("recommend")
    rc.add_argument("query", type=str)
    rc.add_argument("--top-k", type=int, default=3)
    ac = sub.add_parser("add-case")
    ac.add_argument("--category", required=True)
    ac.add_argument("--symptom", required=True)
    ac.add_argument("--screen", required=True)
    ac.add_argument("--root-cause", required=True)
    ac.add_argument("--files", required=True, help="comma-separated repo paths")
    ac.add_argument("--fix", required=True)
    ac.add_argument("--rule-id", default="")
    vs = sub.add_parser("add-visual-sample")
    vs.add_argument("--image", type=Path, required=True)
    vs.add_argument("--shot", required=True)
    vs.add_argument("--roi", required=True)
    vs.add_argument("--box", required=True, help="x0,y0,x1,y1")
    vs.add_argument("--label", type=int, choices=[0, 1], required=True)
    vs.add_argument("--defect-type", default="acceptance_defect")
    vs.add_argument("--run", default="acceptance_feedback")

    args = ap.parse_args()
    if args.cmd == "bootstrap-samples":
        bootstrap_samples()
        return 0
    if args.cmd == "train":
        v = train_visual_mlp()
        t = train_fix_recommender()
        print(json.dumps({"visual_mlp": v, "fix_recommender": t}, ensure_ascii=False, indent=2))
        return 0
    if args.cmd == "merge":
        res = merge_external_kb(args.source, args.source_tag)
        print(json.dumps(res, ensure_ascii=False, indent=2))
        return 0
    if args.cmd == "score":
        res = score_shots(args.shots_dir, args.threshold)
        print(json.dumps(res, ensure_ascii=False, indent=2))
        return 0
    if args.cmd == "recommend":
        res = recommend_fix(args.query, args.top_k)
        print(json.dumps(res, ensure_ascii=False, indent=2))
        return 0
    if args.cmd == "add-case":
        existing = [ln for ln in CASES_FILE.read_text(encoding="utf-8").splitlines() if ln.strip()] if CASES_FILE.exists() else []
        cid = f"C{len(existing) + 1:03d}"
        rec = {
            "id": cid,
            "category": args.category,
            "symptom": args.symptom,
            "screen": args.screen,
            "root_cause": args.root_cause,
            "files": [x.strip() for x in args.files.split(",") if x.strip()],
            "fix_recipe": args.fix,
            "rule_id": args.rule_id,
        }
        with CASES_FILE.open("a", encoding="utf-8") as fh:
            fh.write(json.dumps(rec, ensure_ascii=False) + "\n")
        t = train_fix_recommender()
        print(json.dumps({"added": cid, "retrained": t}, ensure_ascii=False, indent=2))
        return 0
    if args.cmd == "add-visual-sample":
        box = tuple(int(v.strip()) for v in args.box.split(","))
        if len(box) != 4:
            raise ValueError("--box must be x0,y0,x1,y1")
        sample = {
            "run": args.run,
            "shot": args.shot,
            "roi": args.roi,
            "label": args.label,
            "defect_type": "clean" if args.label == 0 else args.defect_type,
            "features": _crop_features(args.image, box),
        }
        KB_DIR.mkdir(parents=True, exist_ok=True)
        with SAMPLES_FILE.open("a", encoding="utf-8") as fh:
            fh.write(json.dumps(sample, ensure_ascii=False) + "\n")
        v = train_visual_mlp()
        print(json.dumps({"added_visual_sample": sample["roi"], "label": args.label, "retrained": v}, ensure_ascii=False, indent=2))
        return 0
    return 0


if __name__ == "__main__":
    sys.exit(main())

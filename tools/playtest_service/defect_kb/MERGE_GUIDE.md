# Abyssal Kitchen QA Mini-Model Knowledge Base & Merge Guide (v0.42.0)

This directory contains the trained local QA mini-models and labeled acceptance datasets for **Abyssal Kitchen** (`kaede1003/abyssal-kitchen`, branch `main`):

| File | Description | v0.42.0 Stats |
|---|---|---|
| `cases.jsonl` | Structured product-defect-to-fix cases (symptom, root cause, files, fix recipe, rule ID) | **154 cases** (`C001–C154`) |
| `visual_samples.jsonl` | 24-dim visual anomaly feature vectors extracted from before/after acceptance screenshots | **345 samples** (125 defects / 220 clean) |
| `visual_mlp.npz` | Trained `24 -> 24 -> 1` visual anomaly MLP weights & normalization stats | **85.22%** train accuracy (0/27 alerts on v0.42.0) |
| `fix_recommender.json` | Trained TF-IDF n-gram defect-to-fix recommender model | **19,667** vocab terms |
| `../rules.json` | Extensible regression rule registry (`R001–R161`, evaluated on every playtest run) | **170 rules** (152 code + 18 pixel) |

## Merging Into Another Session (e.g., `e9a89b80-f5f6-4e7f-8d99-579a457823f7`)

### Option A — Merge Directly From Git (`main`)
```bash
git fetch origin main
mkdir -p /tmp/upstream_kb
git show origin/main:tools/playtest_service/defect_kb/cases.jsonl > /tmp/upstream_kb/cases.jsonl
git show origin/main:tools/playtest_service/defect_kb/visual_samples.jsonl > /tmp/upstream_kb/visual_samples.jsonl
python3 tools/playtest_service/defect_learner.py merge /tmp/upstream_kb
```

### Option B — Merge From Portable Tarball (Google Drive `QA_MiniModel_v0.42.0`)
```bash
python3 tools/playtest_service/defect_learner.py merge abyssal-kitchen-qa-minimodel-v0.42.0.tar.gz
```

The `merge` subcommand:
1. Deduplicates `cases.jsonl` by `(rule_id, symptom)` and `visual_samples.jsonl` by `(shot, roi, label, rounded feature vector)`.
2. Re-indexes case IDs cleanly without clobbering local session cases.
3. Automatically retrains BOTH `visual_mlp.npz` and `fix_recommender.json` on the merged dataset.

## Querying & Scoring
```bash
# Recommend root causes & fix recipes for a new bug report
python3 tools/playtest_service/defect_learner.py recommend "<症状描述>"

# Retrain after adding new cases or visual samples
python3 tools/playtest_service/defect_learner.py train
```

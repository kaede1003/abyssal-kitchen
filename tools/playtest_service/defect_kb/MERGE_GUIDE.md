# Abyssal Kitchen QA Mini-Model Knowledge Base & Merge Guide (v0.41.0)

This directory contains the trained local QA mini-models and labeled acceptance datasets for **Abyssal Kitchen** (`kaede1003/abyssal-kitchen`, branch `art-redesign-v2`):

| File | Description | v0.41.0 Stats |
|---|---|---|
| `cases.jsonl` | Structured product-defect-to-fix cases (symptom, root cause, files, fix recipe, rule ID) | **149 cases** (`C001–C149`) |
| `visual_samples.jsonl` | 24-dim visual anomaly feature vectors extracted from before/after acceptance screenshots | **343 samples** (125 defects / 218 clean) |
| `visual_mlp.npz` | Trained `24 -> 24 -> 1` visual anomaly MLP weights & normalization stats | **86.01%** train accuracy (0/25 alerts on v0.41.0) |
| `fix_recommender.json` | Trained TF-IDF n-gram defect-to-fix recommender model | **18,989** vocab terms |
| `../rules.json` | Extensible regression rule registry (`R001–R156`, evaluated on every playtest run) | **165 rules** (147 code + 18 pixel) |

## Merging Into Another Session (e.g., `e9a89b80-f5f6-4e7f-8d99-579a457823f7`)

### Option A — Merge Directly From Git (`art-redesign-v2`)
```bash
git fetch origin art-redesign-v2
mkdir -p /tmp/upstream_kb
git show origin/art-redesign-v2:tools/playtest_service/defect_kb/cases.jsonl > /tmp/upstream_kb/cases.jsonl
git show origin/art-redesign-v2:tools/playtest_service/defect_kb/visual_samples.jsonl > /tmp/upstream_kb/visual_samples.jsonl
python3 tools/playtest_service/defect_learner.py merge /tmp/upstream_kb
```

### Option B — Merge From Portable Tarball (Google Drive `AbysalKitchen/QA_MiniModel_v0.41.0`)
```bash
python3 tools/playtest_service/defect_learner.py merge abyssal-kitchen-qa-minimodel-v0.41.0.tar.gz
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

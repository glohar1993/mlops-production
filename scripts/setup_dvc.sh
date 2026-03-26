#!/bin/bash
# =============================================================
# DVC Setup — Data Version Control
# =============================================================
# Run once after cloning the repo to initialize data versioning.
# After this, raw data and processed artifacts are tracked by DVC
# (not Git), with S3 as the remote storage backend.
#
# Usage:
#   chmod +x scripts/setup_dvc.sh
#   ./scripts/setup_dvc.sh
# =============================================================
set -euo pipefail

S3_BUCKET="mlops-artifacts-prod-824033490704"
DVC_REMOTE="s3://${S3_BUCKET}/dvc-data"

echo "=== Setting up DVC for MLOps project ==="

# 1. Install DVC with S3 support
pip3 install "dvc[s3]" --quiet

# 2. Initialize DVC (creates .dvc/ directory)
if [ ! -d ".dvc" ]; then
  dvc init
  echo "DVC initialized"
else
  echo "DVC already initialized"
fi

# 3. Configure S3 remote
dvc remote add -d s3store "$DVC_REMOTE" 2>/dev/null || \
  dvc remote modify s3store url "$DVC_REMOTE"
dvc remote modify s3store region us-east-2

echo "DVC remote configured: $DVC_REMOTE"

# 4. Track data files (removes them from Git tracking)
dvc add artifacts/raw/data.csv
dvc add artifacts/processed/X_train.pkl
dvc add artifacts/processed/X_test.pkl
dvc add artifacts/processed/y_train.pkl
dvc add artifacts/processed/y_test.pkl
dvc add artifacts/processed/scaler.pkl
dvc add artifacts/models/model.pkl

echo "Data files tracked by DVC"

# 5. Push data to S3
dvc push

echo "Data pushed to S3 remote"

# 6. Add .dvc files to Git (these are small metadata files — safe to commit)
git add artifacts/raw/data.csv.dvc
git add artifacts/processed/*.dvc
git add artifacts/models/model.pkl.dvc
git add .dvc/config
git add .gitignore
git status

echo ""
echo "=== DVC setup complete ==="
echo "Next steps:"
echo "  git commit -m 'Track training data and model artifacts with DVC'"
echo "  git push"
echo ""
echo "To reproduce any experiment:"
echo "  git checkout <commit>"
echo "  dvc pull"
echo "  python src/model_training.py"

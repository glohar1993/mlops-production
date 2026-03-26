#!/usr/bin/env bash
# ============================================================
# apply-dashboards.sh — Create/update all Grafana dashboard
# ConfigMaps from JSON files, then restart Grafana to reload.
#
# Usage: bash k8s/observability/apply-dashboards.sh
# ============================================================
set -eu

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DASHBOARDS_DIR="${SCRIPT_DIR}/dashboards"

echo "==> Creating/updating Grafana dashboard ConfigMaps..."

kubectl create configmap grafana-dashboard-command-center \
  --from-file=01-command-center.json="${DASHBOARDS_DIR}/01-command-center.json" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create configmap grafana-dashboard-model-perf \
  --from-file=02-model-performance.json="${DASHBOARDS_DIR}/02-model-performance.json" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create configmap grafana-dashboard-drift \
  --from-file=03-drift-monitoring.json="${DASHBOARDS_DIR}/03-drift-monitoring.json" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create configmap grafana-dashboard-pipeline \
  --from-file=04-pipeline.json="${DASHBOARDS_DIR}/04-pipeline.json" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "==> Applying grafana.yaml (deployment + config)..."
kubectl apply -f "${SCRIPT_DIR}/grafana.yaml"

echo "==> Restarting Grafana to pick up new dashboard volumes..."
kubectl rollout restart deployment/grafana

echo "==> Waiting for Grafana rollout..."
kubectl rollout status deployment/grafana --timeout=120s

echo ""
echo "Done. Dashboards available at http://18.189.188.181:30030"
echo ""
echo "  MLOps — Command Center      → /d/mlops-command"
echo "  MLOps — Model Performance   → /d/mlops-model-perf"
echo "  MLOps — Drift & Data Quality→ /d/mlops-drift"
echo "  MLOps — Pipeline & Infra    → /d/mlops-pipeline"
echo "  MLOps — Centralized Logs    → /d/mlops-logs"

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/4] Deploying Headlamp Kubernetes GUI into kube-system..."
kubectl apply -f https://raw.githubusercontent.com/headlamp-k8s/headlamp/bf0f4609c26a5823d1327aef0168c5b01c88555c/kubernetes-headlamp.yaml

echo "[2/4] Applying least-privilege read-only RBAC for Headlamp..."
kubectl apply -f "${SCRIPT_DIR}/headlamp-rbac.yaml"

echo "[3/4] Waiting for Headlamp deployment to become ready..."
kubectl rollout status deployment/headlamp -n kube-system --timeout=300s

echo "[4/4] Generating short-lived (2h) viewer token..."
TOKEN="$(kubectl create token headlamp-viewer -n kube-system --duration=2h)"

echo ""
echo "=================================================================="
echo "Headlamp is ready!"
echo "1. Forward the UI port (run in a terminal, or bind 0.0.0.0 for LAN access):"
echo "   kubectl port-forward -n kube-system svc/headlamp 8081:80 --address 0.0.0.0"
echo "2. Open http://<VM-IP>:8081 in your browser and paste this token:"
echo ""
echo "${TOKEN}"
echo "=================================================================="

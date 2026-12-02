#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

echo "[1/3] Applying hardened application manifests..."
kubectl apply -f "${ROOT_DIR}/k8s/app/"

echo "[2/3] Waiting for deployment/adb-hello rollout..."
kubectl rollout status deployment/adb-hello -n hello-app --timeout=120s

echo "[3/3] Verifying pod status and security context..."
kubectl get pods -n hello-app -o wide
echo ""
echo "To test locally:"
echo "  kubectl port-forward -n hello-app svc/adb-hello 8080:80"
echo "  curl -s http://127.0.0.1:8080/healthz"
echo "  curl -s http://127.0.0.1:8080/"

#!/usr/bin/env bash
set -euo pipefail

POD_CIDR="10.244.0.0/16"

if [[ -f /etc/kubernetes/admin.conf ]]; then
  echo "Cluster already initialized (/etc/kubernetes/admin.conf exists)."
  echo "Run scripts/reset-cluster.sh first if you want a clean rebuild."
  exit 0
fi

echo "[1/4] Initializing single-node Kubernetes control plane via kubeadm..."
sudo kubeadm init --pod-network-cidr="${POD_CIDR}"

echo "[2/4] Configuring kubeconfig for user '${USER}'..."
mkdir -p "${HOME}/.kube"
sudo cp -f /etc/kubernetes/admin.conf "${HOME}/.kube/config"
sudo chown "$(id -u):$(id -g)" "${HOME}/.kube/config"

echo "[3/4] Removing control-plane NoSchedule taint for single-node scheduling..."
kubectl taint nodes --all node-role.kubernetes.io/control-plane- || true

echo "[4/4] Installing Flannel CNI..."
kubectl apply -f https://github.com/flannel-io/flannel/releases/download/v0.28.11/kube-flannel.yml

echo "Waiting for node to report Ready..."
kubectl wait --for=condition=Ready node --all --timeout=300s

echo ""
echo "Cluster is Ready! Control-plane pods in kube-system:"
kubectl get pods -n kube-system

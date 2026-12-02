#!/usr/bin/env bash
set -euo pipefail

echo "Resetting kubeadm cluster state..."
sudo kubeadm reset -f
sudo rm -rf /etc/cni/net.d
rm -rf "${HOME}/.kube/config"
echo "Reset complete."

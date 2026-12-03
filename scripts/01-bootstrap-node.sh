#!/usr/bin/env bash
set -euo pipefail

# Installs containerd and Kubernetes (kubeadm, kubelet, kubectl) v1.31 on Ubuntu/Debian.
K8S_MINOR="v1.31"

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run as root (e.g., sudo $0)" >&2
  exit 1
fi

echo "[1/5] Disabling swap (required by kubelet for predictable memory accounting)..."
swapoff -a
sed -i '/\sswap\s/s/^/#/' /etc/fstab

echo "[2/5] Loading kernel modules and setting sysctl networking parameters..."
cat <<EOF >/etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF
modprobe overlay
modprobe br_netfilter

cat <<EOF >/etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sysctl --system

echo "[3/5] Installing containerd..."
apt-get update
apt-get install -y apt-transport-https ca-certificates curl gpg containerd conntrack

mkdir -p /etc/containerd
containerd config default >/etc/containerd/config.toml
# Align containerd cgroup driver with kubelet (systemd) to avoid cgroup driver mismatch.
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
systemctl enable containerd

echo "[4/5] Adding Kubernetes ${K8S_MINOR} apt repository..."
mkdir -p -m 755 /etc/apt/keyrings
curl -fsSL "https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/Release.key" \
  | gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg

echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/ /" \
  >/etc/apt/sources.list.d/kubernetes.list

echo "[5/5] Installing and holding kubelet, kubeadm, kubectl..."
apt-get update
apt-get install -y kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl
systemctl enable kubelet

if command -v ufw >/dev/null 2>&1 && ufw status | grep -q "Status: active"; then
  echo "UFW is active: allowing pod CIDR (10.244.0.0/16) and Kubernetes API (6443/tcp)..."
  ufw allow 6443/tcp
  ufw allow from 10.244.0.0/16
  ufw route allow from 10.244.0.0/16
  ufw route allow to 10.244.0.0/16
fi

echo "Node bootstrap complete. Next: run scripts/02-init-cluster.sh"

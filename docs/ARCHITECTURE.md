# Architecture & Security Decisions

This document captures the **"why"** behind each technical choice in this repository.

## 1. Why `kubeadm` instead of `k3s` or `minikube`?
- **Control-plane visibility:** `kubeadm` runs `kube-apiserver`, `kube-controller-manager`, `kube-scheduler`, and `etcd` as static pods in `kube-system`, making their logs directly inspectable in the Kubernetes GUI. (`k3s` compiles control-plane components into a single binary/systemd unit, so those pods do not exist separately.)
- **Production parity:** Bootstrapping `containerd`, kernel modules (`overlay`, `br_netfilter`), `sysctl` forwarding, and `kubeadm init` mirrors how self-managed clusters actually operate.

## 2. Why `SystemdCgroup = true` in `containerd`?
- Modern Ubuntu releases use `systemd` as PID 1 and the cgroup manager. `kubelet` defaults to the `systemd` cgroup driver, while `containerd` defaults to `cgroupfs`. Mismatched cgroup drivers cause resource-accounting instability under load; aligning both to `systemd` is required for a healthy node.

## 3. Why Headlamp with a Read-Only `ClusterRole`?
- Binding `cluster-admin` to a dashboard ServiceAccount is a common security anti-pattern.
- `k8s/gui/headlamp-rbac.yaml` grants `get`/`list`/`watch` on cluster resources and `pods/log` so operators can inspect control-plane logs, while **explicitly excluding `secrets` and `pods/exec`** and using a short-lived (`2h`) token via `kubectl create token`.

## 4. Container & Pod Hardening Trade-Offs
- **Zero third-party Python dependencies:** Using Python's `http.server` eliminates `pip` supply-chain and CVE surface area.
- **Non-root UID `10001`:** High UID avoids collisions with host system users; paired with `runAsNonRoot: true` and `allowPrivilegeEscalation: false`.
- **`readOnlyRootFilesystem: true` + `PYTHONDONTWRITEBYTECODE=1`:** With a read-only root filesystem, Python cannot write `__pycache__/*.pyc` files; disabling bytecode generation keeps startup clean without needing an `emptyDir` mount.
- **`automountServiceAccountToken: false`:** The app does not call the Kubernetes API, so mounting a ServiceAccount JWT would only increase blast radius if the container were compromised.
- **`NetworkPolicy`:** Restricts ingress to TCP `8080` and sets `egress: []` because the service makes no outbound calls. Note: Flannel is a pure L3 overlay CNI and does not enforce `NetworkPolicy` at runtime—the manifest provides defense-in-depth rules enforced when deployed with a policy-aware CNI (e.g., Calico or Cilium).

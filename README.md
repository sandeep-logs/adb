# ADB Safegate — DevOps Technical Assignment

Single-node Linux Kubernetes cluster (`kubeadm`), least-privilege Kubernetes GUI (**Headlamp**), security-hardened Python container, and automated CI/CD pipeline (GitHub Actions + Trivy + GHCR).

---

## Repository Structure

```text
.
├── .github/workflows/containers.yml  # Unit tests, Hadolint, kubeconform, Trivy CVE scan, GHCR push
├── app/
│   ├── Dockerfile             # Multi-stage, non-root (UID 10001), read-only FS compatible
│   ├── app.py                 # Stdlib HTTP server (/ and /healthz) with graceful SIGTERM
│   └── test_app.py            # Unit tests
├── docs/
│   ├── ARCHITECTURE.md        # Design & security decisions ("the why")
│   └── screenshots/           # Control-plane pod logs screenshot from Headlamp GUI
├── k8s/
│   ├── app/                   # Namespace (PSS restricted), SA, Deployment, Service, NetworkPolicy
│   └── gui/                   # Headlamp read-only RBAC + installer script
└── scripts/
    ├── 01-bootstrap-node.sh   # OS prereqs, containerd (SystemdCgroup=true), kubeadm/kubelet/kubectl v1.31
    ├── 02-init-cluster.sh     # kubeadm init, untaint control-plane, Flannel CNI
    ├── 03-deploy-app.sh       # Deploy hardened Python app & verify rollout
    └── reset-cluster.sh       # Clean teardown for repeatable testing
```

---

## Prerequisites (Local Workstation)

- **OS:** Ubuntu 22.04 LTS or 24.04 LTS (tested on a VirtualBox VM: 2+ vCPUs, 4+ GB RAM, 20+ GB disk)
- **Network:** Internet access for `apt`, Flannel CNI, Headlamp manifest, and `ghcr.io` image pull

---

## Step-by-Step Replication From Scratch

### 1. Clone the Repository on the Linux Node

```bash
sudo apt-get update && sudo apt-get install -y git
git clone https://github.com/sandeep-logs/adb.git
cd adb
chmod +x scripts/*.sh k8s/gui/install-headlamp.sh
```

### 2. Bootstrap the Node & Initialize the Single-Node Cluster

```bash
# Install containerd, kubelet, kubeadm, kubectl (v1.31) and configure sysctl/swap
sudo ./scripts/01-bootstrap-node.sh

# Initialize control plane, untaint node for single-node scheduling, install Flannel CNI
./scripts/02-init-cluster.sh
```

Verify the node and control-plane static pods (`kube-apiserver`, `kube-controller-manager`, `kube-scheduler`, `etcd`) are running:

```bash
kubectl get nodes
kubectl get pods -n kube-system
```

### 3. Deploy the Kubernetes GUI (Headlamp) with Least-Privilege RBAC

```bash
./k8s/gui/install-headlamp.sh
```

In a separate terminal, forward the Headlamp service port:

```bash
kubectl port-forward -n kube-system svc/headlamp 8081:80 --address 0.0.0.0
```

Open `http://<VM-IP>:8081` (or `http://127.0.0.1:8081`), paste the short-lived viewer token printed by `install-headlamp.sh`, and inspect `kube-system` pods (`kube-apiserver-*`, `kube-controller-manager-*`) and their live logs directly in the GUI.

> **Control-Plane Logs, Cluster & RBAC Verification Screenshots:**
>
> ![Headlamp Cluster Pods](docs/screenshots/headlamp-pods.png)
>
> ![Headlamp Control-Plane Logs](docs/screenshots/headlamp-control-plane-logs.png)
>
> ![Headlamp Deployments](docs/screenshots/headlamp-deployments.png)
>
> ![Headlamp DaemonSets](docs/screenshots/headlamp-daemonsets.png)
>
> ![Headlamp Read-Only RBAC (ConfigMap Edit Forbidden)](docs/screenshots/headlamp-rbac-readonly-configmap.png)
>
> ![Headlamp Least-Privilege RBAC (Secrets Denied)](docs/screenshots/headlamp-rbac-secrets-denied.png)

### 4. Deploy the Hardened Python "Hello World" Application

```bash
./scripts/03-deploy-app.sh
```

Test the live endpoints:

```bash
kubectl port-forward -n hello-app svc/adb-hello 8080:80
curl -s http://127.0.0.1:8080/healthz
curl -s http://127.0.0.1:8080/
```

### 5. Run Python Unit Tests Locally

```bash
python3 -m unittest discover -s app -v
```

### 6. Clean Reset (Optional)

```bash
./scripts/reset-cluster.sh
```

---

## Security & Design Highlights

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the full breakdown. Key principles applied:

- **Cluster:** `kubeadm` + `containerd` with `SystemdCgroup = true` (matches `kubelet` cgroup driver) and pinned Kubernetes `v1.31` packages (`apt-mark hold`).
- **GUI RBAC:** Headlamp uses a dedicated `ServiceAccount` (`headlamp-viewer`) bound to a **read-only** `ClusterRole` (`get`/`list`/`watch` on workloads and `pods/log`), intentionally excluding `secrets` and `pods/exec`.
- **Container:** Multi-stage `Dockerfile`, stdlib-only Python (zero pip dependencies), non-root `UID 10001`, `PYTHONDONTWRITEBYTECODE=1`, `PYTHONUNBUFFERED=1`, and `HEALTHCHECK`.
- **Pod Security:** `hello-app` namespace enforces Kubernetes Pod Security Standards (`restricted`), `automountServiceAccountToken: false`, `readOnlyRootFilesystem: true`, `allowPrivilegeEscalation: false`, `capabilities.drop: ["ALL"]`, resource limits, and a `NetworkPolicy` blocking all egress and restricting ingress to TCP `8080`.
- **CI/CD:** GitHub Actions runs unit tests, `hadolint`, `kubeconform`, builds the image, gates on **Trivy** (`CRITICAL`/`HIGH`), and pushes to `ghcr.io/sandeep-logs/adb-hello`.

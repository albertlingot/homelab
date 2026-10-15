# Kubernetes infrastructure

This directory contains the GitOps-managed Kubernetes configuration for my homelab. The cluster runs Talos Linux VMs on Proxmox, it is provisioned with OpenTofu, uses Cilium for networking and Gateway API and it uses Argo CD to reconcile applications from this repository.

## Cluster overview

- One control-plane node and two worker nodes.
- Talos Linux; Kubernetes version is configured in `../opentofu/variables.tf`.
- Cilium provides the CNI, kube-proxy replacement, LoadBalancer IPAM, L2 announcements, and Gateway API implementation.
- Argo CD manages the resources under `apps/` after bootstrap.
- SOPS with Age encrypts Kubernetes secrets committed to `secrets/`.
- Longhorn provides persistent volumes; Prometheus uses an 8 GiB Longhorn volume.

The current Gateway API address is `192.168.30.100`. It is allocated from the Cilium LoadBalancer pool declared in `apps/infrastructure/cilium/lb-ip-pool.yaml` and announced on the LAN by Cilium L2 announcements.

The second Gateway API address is `192.168.30.101`. It is used to share applications to my wifi network without sharing my infrastructure applications.

## Repository layout

```text
bootstrap/       Cilium and Argo CD installation configuration
apps/
  applications/  Argo CD Applications and AppProjects
  infrastructure/ Infrastrcutrue applications manifests and helm values for Cilium, certificates, DNS, storage, monitoring, namespaces
  workloads/     User-facing application manifests and Helm values
secrets/         SOPS-encrypted Kubernetes Secret manifests
docs/            Architecture and operations guides
```

The root Argo CD Application watches `apps/applications/`. Those Application resources then reconcile their own sources. Most changes are made in Git and deployed by Argo CD.

## Applications

| Component | Namespace | Source / configuration | Purpose |
|---|---|---|---|
| Cilium | `kube-system` | values in `bootstrap/cilium/cilium-values.yaml`; additional resources in `apps/infrastructure/cilium/` | CNI, service routing, LoadBalancer IPAM, L2 announcements, Gateway API |
| cert-manager | `cert-manager` | issuer and certificate resources in `apps/infrastructure/security/cert-manager/` | ACME DNS-01 certificate through Cloudflare |
| ExternalDNS | `external-dns` | AdGuard webhook provider | Creates DNS records from labeled HTTPRoutes attached to `lan-gateway` and `app-gateway` |
| Longhorn | `longhorn-system` | Persistent storage |
| Prometheus | `monitoring` | values in `apps/infrastructure/monitoring/prometheus/values.yaml` | Metrics collection and storage; includes kube-state-metrics |
| Grafana | `monitoring` | values in `apps/infrastructure/monitoring/grafana/values.yaml` | Dashboards and Prometheus visualization |
| node-exporter | `node-monitoring` | Host-level metrics; runs separately from the monitoring namespace |
| Draw.io | `apps-drawio` | Manifests in `apps/workloads/drawio/` | Diagram editor |
| BentoPDF | `apps-pdfs` | values and route in `apps/workloads/bentopdf/` | Browser-based PDF tools |

For detailed networking, monitoring, security, and workload behavior, see [Cilium](docs/Cilium.md), [Monitoring](docs/Monitoring.md), [Security](docs/Security.md), and [Workloads](docs/Workloads.md).

## Bootstrap

Bootstrap is required only when creating or recovering the cluster. The live cluster is subsequently managed by Argo CD.

### 1. Install Gateway API CRDs

The Cilium installation enables Gateway API, so install its CRDs before installing Cilium. The manifests below match the version currently documented by this repository:

```bash
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_gatewayclasses.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_gateways.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_httproutes.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_referencegrants.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_grpcroutes.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_backendtlspolicies.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_tlsroutes.yaml
```

### 2. Install Cilium

```bash
helm repo add cilium https://helm.cilium.io/
helm repo update
helm upgrade --install cilium cilium/cilium \
  --namespace kube-system \
  --version 1.20.2 \
  -f bootstrap/cilium/cilium-values.yaml
```

Wait for Cilium and Kubernetes nodes:

```bash
kubectl rollout status daemonset/cilium -n kube-system
kubectl get nodes
```

### 3. Install Argo CD and apply the root Application

Create the namespace, configure the Age and Git credentials as described below, then install Argo CD with the repository's bootstrap values:

```bash
kubectl apply -f bootstrap/argocd/namespace.yaml
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update
helm upgrade --install argocd argo/argo-cd \
  --namespace argocd \
  -f bootstrap/argocd/argocd-values.yaml
```

After verifying the Argo CD pods are running, apply the root Application:

```bash
kubectl apply -f bootstrap/argocd/root-application.yaml
```

The root Application watches `apps/applications/` on the configured Git branch. It creates child Applications that manage infrastructure and workloads.

## Secret management

Secrets committed to Git must be encrypted with SOPS and Age. Keep the Age private key outside the repository. The public recipient and encryption rules are in `.sops.yaml`.

Create an Age key if needed:

```bash
mkdir -p ~/.age
age-keygen -o ~/.age/key.txt
chmod 600 ~/.age/key.txt
export SOPS_AGE_KEY_FILE="$HOME/.age/key.txt"
```

The Argo CD SOPS Config Management Plugin needs the private key in the `argocd` namespace. Create the bootstrap Secret locally:

```bash
kubectl create secret generic sops-age \
  --namespace=argocd \
  --from-literal=age.agekey="$(cat ~/.age/key.txt)"
```

Argo CD also needs read access to the private Git repository. Follow the [repository credentials](#repository-credentials) instructions. Never commit plaintext credentials or the Age private key.

To encrypt a Kubernetes Secret manifest before committing it:

```bash
sops --encrypt --in-place path/to/secret.sops.yaml
```

The SOPS plugin decrypts encrypted manifests during Argo CD rendering; plaintext output is not stored in Git.

### Repository credentials

The Secret needs Argo CD's repository label. Create `secrets/github-repo-secret.sops.yaml` with the following structure, replacing the placeholders locally:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: github-repo-creds
  namespace: argocd
  labels:
    argocd.argoproj.io/secret-type: repository
type: Opaque
stringData:
  type: git
  url: URL_TO_YOUR_REPOSITORY
  username: GIT_USERNAME
  password: GIT_TOKEN
```

Encrypt it before staging or committing:

```bash
sops --encrypt --in-place secrets/github-repo-secret.sops.yaml
```

If the Secret is needed before Argo CD can decrypt repository files, decrypt it locally and apply it during bootstrap:

```bash
sops --decrypt secrets/github-repo-secret.sops.yaml | kubectl apply -f -
```

## Operating GitOps

- Commit and push declarative changes to the branch configured by the relevant Argo CD Application.
- Check sync and health in Argo CD after reconciliation.
- Use `argocd app manifests <application>` or `helm template` to inspect generated Kubernetes resources before rollout.
- Use `kubectl` for inspection and troubleshooting. Avoid applying changes directly to Argo-managed resources unless performing an intentional, temporary diagnostic.
- For workloads, inspect pod and container security contexts, init containers, writable mounts, and service-account token mounts after deployment. See [Security](docs/Security.md).

## Documentation

- [Cilium networking and Gateway API](docs/Cilium.md)
- [Monitoring stack](docs/Monitoring.md)
- [Workload deployments](docs/Workloads.md)
- [Container and namespace security](docs/Security.md)

## References

- [Cilium documentation](https://docs.cilium.io/en/stable/)
- [Argo CD documentation](https://argo-cd.readthedocs.io/en/stable/)
- [SOPS documentation](https://getsops.io/docs/)
- [Age](https://github.com/FiloSottile/age)
- [Kubernetes Gateway API](https://gateway-api.sigs.k8s.io/docs/introduction/)

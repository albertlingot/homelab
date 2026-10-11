# Kubernetes Homelab

GitOps-managed Kubernetes homelab running on Talos Linux, provisioned with OpenTofu, using Cilium for networking and Argo CD for continuous deployment.

## Architecture

The cluster currently consists of:

- 1 Kubernetes control-plane node
- 2 Kubernetes worker nodes
- Talos Linux as the operating system
- Cilium as the CNI
- Cilium LB IPAM and L2 Announcements for LAN-accessible LoadBalancer services
- Cilium Gateway API support
- Argo CD for GitOps
- SOPS + Age for encrypted secrets

The general deployment flow is:

```mermaid
---
title General Deployment
---
flowchart TD
    A["Opentofu"] --> B["Talos Kubernetes Cluster"]
    B --> C["Boostrap Cilium"]
    C --> D["Kubernetes Nodes become 'Ready'"]
    D --> E["`Bootstrap Argo CD:
    - Inject Age private key
    - Inject Git repository credentials
    - Install SOPS Config Management Plugins`"]
    E --> F["Apply Root Application"]
    F --> G["`Argo CD takes over:
    - Cilium Configuration
    - Encrypted Kubernetes secrets
    - Workloads`"]
```

## Bootstrap vs GitOps

The repository intentionally separates resources required to make GitOps possible from resources that are subsequently managed by Argo CD.

bootstrap/ : Components required before Argo CD can manage the cluster

apps/ : Resources managed continuously by Argo CD

secrets/ : SOPS-encrypted Kubernetes secrets managed through Argo CD

Cilium is initially installed during bootstrap because Kubernetes networking must be functional before Argo CD can run correctly.

Argo CD then manages the additional Cilium configuration.

## Bootstrap 

### Install Gateway API CRDs

Cilium Gateway API support requires the Kubernetes Gateway API CRDs to exist before Cilium is installed with Gateway API enabled.

```bash
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_gatewayclasses.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_gateways.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_httproutes.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_referencegrants.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_grpcroutes.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_backendtlspolicies.yaml
kubectl apply --server-side -f https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/v1.6.1/config/crd/standard/gateway.networking.k8s.io_tlsroutes.yaml
```

### Install Cilium

Add the Cilium Helm repository : 

```bash
helm repo add cilium https://helm.cilium.io/
helm repo update
```

Install Cilium :

```bash
helm upgrade --install cilium cilium/cilium \
  --namespace kube-system \
  --version 1.20.2 \
  -f bootstrap/cilium/cilium-values.yaml
```
Wait for Cilium to become availanle:

```bash
kubectl rollout status daemonset/cilium -n kube-system
```

Then verify that all Kubernetes nodes become Ready : 

```bash
kubectl get nodes
```

Add labels roles to worker nodes : 
```bash
kubectl label nodes k8s-worker-1 k8s-worker-2 \
  node-role.kubernetes.io/worker=
```


Expected state : 

```bash
NAME           STATUS   ROLES           AGE   VERSION
k8s-cp-1       Ready    control-plane   20h   v1.36.4
k8s-worker-1   Ready    worker          20h   v1.36.4
k8s-worker-2   Ready    worker          20h   v1.36.4
```

### Secret Management

Secrets stored in Git are encrypted using SOPS with Age. Plaintext credentials must never be committed.

#### Age
Create an Age key pair : 

```bash
mkdir -p ~/.age
age-keygen -o ~/.age/key.txt
chmod 600 ~/.age/key.txt
export SOPS_AGE_KEY_FILE="$HOME/.age/key.txt"
```

The private Age key remains outside Git. The public Age is specified in .sops.yaml .

#### SOPS Configuration

Example : 

```yaml
creation_rules:
  - path_regex: .*secrets/.*\.yaml$
    age: age1ql3z7hjy54pw3hyww5ayyfg7zqgvc7w3j2elw8zmrj2kg5sfn9aqmcac8p,
    encrypted_regex: '^(data|stringData|password|secret|key|token|credential|connectionString)$'*
```

Only encrypted files should be committed under "secrets/". 

### Argo CD

Create the argocd namespace : 

```bash
kubectl create namespace argocd
```

#### Inject Age private key
Argo CD's SOPS Config Management Plugin requires access to the Age private key.

```bash
kubectl create secret generic sops-age \
                    --namespace=argocd \
                    --from-literal=age.agekey="$(cat ~/.age/key.txt)"
```

The private Age key is never stored unencrypted in Git.

#### Inject Git repository credentials
Argo CD needs credentials before it can clone the private Git repository.
First create a Personal Access Tokens on Github in order for Argo CD to read the repository. Read access to code and metadata is enough for argo CD to operate.

Create a secret for the Git credentials : 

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
    url: URL_TO_YOUR_REPO
    username: GIT_USERNAME
    password: GIT_TOKEN
```
Then you can encrypt it : 

```bash
sops --encrypt --in-place secrets/github-repo-secret.sops.yaml
```

Once done, you can export it to Kubernetes : 

```bash
sops --decrypt secrets/github-repo-secret.sops.yaml | kubectl apply -f -
```

#### Install Argo CD

Add the Argo Helm repository : 

```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update
```

Install Argo CD : 

```bash
helm upgrade --install argocd argo/argo-cd --namespace argocd -f bootstrap/argocd/argocd-values.yaml
```

Check that all Argo CD pods are running:
```bash
kubectl get pods -n argocd
```

The repo-server should include both the normal Argo container and the SOPS CMP sidecar.

#### GitOps Setup
Once Argo CD is running, apply the root Application:

```bash
kubectl apply -f bootstrap/argocd/root-application.yaml
```

The root Application points to:

```bash
kubernetes/apps/applications/
```

and creates the child Argo CD Applications stored there.

## Applications

Detailed documentation for each applications is maintained under docs/.

- [Cilium](docs/Cilium.md)
- [Monitoring](docs/Monitoring.md)

## Sources
- [Cilium Documentation](https://docs.cilium.io/en/stable/)
- [Argo CD Documentation](https://argo-cd.readthedocs.io/en/stable/)
- [SOPS + Age withoout Secrets Server](https://www.systemshardening.com/articles/cicd/sops-age-gitops-secrets/)
- [SOPS Documentation](https://getsops.io/docs/)
- [Age Documentation](https://github.com/FiloSottile/age)
- [Kubernetes Gateway API](https://gateway-api.sigs.k8s.io/docs/introduction/)

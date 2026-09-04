# Kubernetes Infrastructure

## Configure Cilium : 

Deploy Cilium with Talos-specific paths (redirecting CNI binaries to /var/lib/cni/bin to accommodate Talos's read-only filesystem):

```bash
# 1. Install Gateway API CRDs (Required before enabling gatewayAPI)
kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml

# 2. Add & Update Cilium Helm Repository
helm repo add cilium https://helm.cilium.io/
helm repo update

# 3. Install Cilium for Talos Linux
helm install cilium cilium/cilium \
  --namespace kube-system \
  --version 1.19.2 \
    --namespace kube-system \
    --set ipam.mode=kubernetes \
    --set kubeProxyReplacement=true \
    --set securityContext.capabilities.ciliumAgent="{CHOWN,KILL,NET_ADMIN,NET_RAW,IPC_LOCK,SYS_ADMIN,SYS_RESOURCE,DAC_OVERRIDE,FOWNER,SETGID,SETUID}" \
    --set securityContext.capabilities.cleanCiliumState="{NET_ADMIN,SYS_ADMIN,SYS_RESOURCE}" \
    --set cgroup.autoMount.enabled=false \
    --set cgroup.hostRoot=/sys/fs/cgroup \
    --set k8sServiceHost=localhost \
    --set k8sServicePort=7445```

## Secret Management (SOPS+Age)

Encrypt secrets and commit the ciphertext. SOPS, Bitnami Sealed Secrets. The ciphertext lives in git. Decryption happens at apply time, either by the controller or by the CI runner. Git remains the single source of truth including secrets, because the plaintext can always be recovered by whoever holds the decryption key. This is the approach this article covers.

Reference secrets from git but store values elsewhere using an operator. External Secrets Operator creates Kubernetes Secrets from external stores using CRDs committed to git — the values themselves never touch git. Covered separately.

## Configure .sops.yaml for the Repository

### Age 

```bash
mkdir -p ~/.age
age-keygen -o ~/.age/key.txt
chmod 600 ~/.age/key.txt
```

### SOPS

.sops.yaml at repository root tells SOPS which encryption keys to use for which file paths. Path matching uses Go’s regexp syntax against file paths relative to .sops.yaml.

```yaml
- path_regex: .*secrets/.*\.yaml$
    age: age1ql3z7hjy54pw3hyww5ayyfg7zqgvc7w3j2elw8zmrj2kg5sfn9aqmcac8p,
    encrypted_regex: '^(data|stringData|password|secret|key|token|credential|connectionString)$'
```

The encrypted_regex is a field name filter. Only fields whose keys match this regex have their values encrypted. Everything else — apiVersion, kind, metadata.name, metadata.namespace — stays plaintext, keeping the manifest diff-able and readable.

Verify the regex covers your actual field names before committing secrets. If your application uses connectionString or DATABASE_URL as field names, add them explicitly. A field that does not match stays plaintext silently.


```bash
kubectl create namespace argocd
kubectl create secret generic sops-age \
                    --namespace=argocd \
                    --from-literal=age.agekey="$(cat ~/.age/key.txt)"
```

## ArgoCD

### Installation

```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm update
helm upgrade --install argocd argo/argo-cd \
                        --namespace argocd \
                        -f bootstrap/argocd/argocd-values.yaml
```

### Setup

## TODO
Make Argocd conenct to github. Make root application. Test Secret with sops + verification. 


## Sources

- [SOPS + Age withoout Secrets Server](https://www.systemshardening.com/articles/cicd/sops-age-gitops-secrets/)

- [SOPS](https://getsops.io/docs/)

- [Age](https://github.com/FiloSottile/age)

# Monitoring

The monitoring stack collects Kubernetes object state, node metrics, and Prometheus time series, then presents them in Grafana. Its 
configuration is GitOps-managed by Argo CD.

## Components

| Component | Namespace | Deployment | Purpose |
|---|---|---|---|
| Prometheus | `monitoring` | Prometheus community Helm chart `29.31.1` | Scrapes and stores metrics; 7-day retention and an 8 GiB Longhorn volume |
| kube-state-metrics | `monitoring` | Subchart `8.5.0`, included with Prometheus | Exposes metrics derived from Kubernetes API object state |
| Grafana | `monitoring` | Grafana community Helm chart `13.2.5` | Dashboards and Prometheus visualization |
| node-exporter | `node-monitoring` | Prometheus community Helm chart `4.57.0` | Exposes host and operating-system metrics |

Prometheus also has scrape configurations for Kubernetes API servers, nodes, kubelet/cAdvisor, annotated Services and Pods, and Prometheus 
itself. Actual target availability is visible in Prometheus under **Status → Targets**.

```text
Kubernetes API ──→ kube-state-metrics ───────┐
Kubernetes nodes ────────────────────────────┤
kubelet / cAdvisor ─────────────────────────┤
node-exporter ───────────────────────────────┤
                                             ↓
                                         Prometheus
                                             ↓ PromQL
                                          Grafana
```

Prometheus uses a pull model: it periodically requests metrics from scrape targets. kube-state-metrics reports object state (for example, desired and available replicas); node-exporter reports host-level measurements (for example, CPU, memory, filesystems, and network interfaces); kubelet/cAdvisor reports container resource usage. These are complementary metric sources.

## GitOps and configuration

The Argo CD Applications are in `apps/applications/`:

- `prometheus.yaml`
- `grafana.yaml`
- `node-exporter.yaml`

The Prometheus and Grafana Applications use a Helm chart repository plus values from this Git repository. Their values are stored at:

- `apps/infrastructure/monitoring/prometheus/values.yaml`
- `apps/infrastructure/monitoring/grafana/values.yaml`

Node Exporter is installed as its own application and namespace rather than enabled as the Prometheus chart's node-exporter subchart.

To render the pinned charts locally from the `kubernetes/` directory:

```bash
helm template prometheus prometheus \
  --repo https://prometheus-community.github.io/helm-charts \
  --version 29.31.1 \
  --namespace monitoring \
  -f apps/infrastructure/monitoring/prometheus/values.yaml
```

```bash
helm template grafana grafana \
  --repo https://grafana-community.github.io/helm-charts \
  --version 13.2.5 \
  --namespace monitoring \
  -f apps/infrastructure/monitoring/grafana/values.yaml
```

These commands render manifests locally; they do not install or update the applications.

## Storage and retention

Prometheus retains seven days of metrics and stores its time-series database on an 8 GiB PVC using the `longhorn` StorageClass. The volume is mounted at `/data`.

Grafana persistence is disabled. Its current database and data directory use an `emptyDir`, so data written only to Grafana's local database is ephemeral across Pod replacement. Dashboards are supplied using the `grafana-dashboards` ConfigMap, and the Prometheus datasource and dashboard provider are configured from Helm values.

## Security settings

The rendered manifests for Prometheus, kube-state-metrics, and Grafana have been checked. Their security settings are declared in the respective values files:

- Grafana runs as UID/GID `472`, uses `RuntimeDefault` seccomp, disables privilege escalation, drops all capabilities, and has a read-only root filesystem.
- Prometheus runs as UID/GID `65534`, uses `RuntimeDefault` seccomp, disables privilege escalation, drops all capabilities, and has a read-only root filesystem. Its `/data` volume remains writable.
- The Prometheus configuration-reloader container disables privilege escalation, drops all capabilities, and has a read-only root filesystem. It inherits the Pod's non-root identity and seccomp profile.
- kube-state-metrics runs as UID/GID `65534`, uses `RuntimeDefault` seccomp, disables privilege escalation, drops all capabilities, and has a read-only root filesystem.
- Grafana's Kubernetes service-account token automount is disabled. Prometheus and kube-state-metrics retain API access because their discovery/collection functions require it.

## Useful checks

Check the monitoring Pods and restart counts:

```bash
kubectl get pods -n monitoring
kubectl get pods -n node-monitoring
```

Check Deployments:

```bash
kubectl rollout status deployment/grafana -n monitoring
kubectl rollout status deployment/prometheus-server -n monitoring
kubectl rollout status deployment/prometheus-kube-state-metrics -n monitoring
```

Review logs. Prometheus has a config-reloader sidecar, so use `--all-containers`:

```bash
kubectl logs -n monitoring deployment/grafana -c grafana --since=10m
kubectl logs -n monitoring deployment/prometheus-server --all-containers=true --prefix=true --since=10m
kubectl logs -n monitoring deployment/prometheus-kube-state-metrics -c kube-state-metrics --since=10m
```

Useful PromQL queries:

```promql
up
node_uname_info
node_memory_MemAvailable_bytes
machine_cpu_cores
kube_node_status_allocatable{resource="cpu"}
kube_pod_info
```

`up` reports whether a target's most recent scrape succeeded. `kube_pod_info` is a basic check that kube-state-metrics data is reaching Prometheus.

## Disabled features

- **Alertmanager** is disabled; there is no alert routing configuration in the current stack.
- **Pushgateway** is disabled; current jobs do not require a push endpoint.
- The Prometheus chart's **node-exporter subchart** is disabled because node-exporter is installed separately.

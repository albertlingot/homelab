# Monitoring

The goal of the monitoring stack is to understand the health and resource usage of the Kubernetes cluster and, later, the applications running on it.

The stack is intentionally lightweight to preserve CPU and RAM for workloads.

Current components:

- Prometheus
- kube-state-metrics
- node-exporter
- Kubernetes kubelet / cAdvisor metrics
- Grafana (to be added)

## Architecture

Prometheus is the central metrics collector and time-series database.

It discovers metrics endpoints in Kubernetes, periodically scrapes them, and stores the resulting time series.

```text
Kubernetes API ────────────────┐
                              │
kube-state-metrics ────────────┤
                              │
kubelet / cAdvisor ────────────┤
                              ↓
node-exporter ───────────→ Prometheus
                              │
                              ↓
                           PromQL
                              │
                              ↓
                         Grafana later
```

Prometheus normally uses a pull model:

```text
Prometheus
    │
    │ GET /metrics
    ↓
metrics endpoint
```

Instead of applications sending metrics to Prometheus, Prometheus periodically requests them.

## Prometheus


Prometheus is deployed through Argo CD using the official prometheus-community/prometheus Helm chart.

The Helm chart comes from: https://prometheus-community.github.io/helm-charts

while our custom Helm values are stored in the homelab Git repository.

The Argo CD Application therefore uses two sources:

```text
Prometheus Helm repository
        +
Homelab Git repository
        ↓
      Argo CD
        ↓
   rendered manifests
        ↓
 Kubernetes cluster
```

The Git repository is referenced using: "ref: values"
which allows the Helm source to load: $values/kubernetes/apps/infrastructure/monitoring/prometheus/values.yaml

### kube-state-metrics

kube-state-metrics reads the Kubernetes API and converts the state of Kubernetes objects into Prometheus metrics.

It answers questions such as:

- Is a node Ready?
- How many replicas should a Deployment have?
- How many replicas are actually available?
- Is a PVC Bound?
- Is a Pod Pending?

**Example metrics include:**

```text
kube_node_status_condition
kube_deployment_status_replicas_available
kube_pod_status_phase
```

It describes Kubernetes state, rather than physical machine resource usage.

### node-exporter

node-exporter exposes operating-system and machine metrics:

- CPU
- RAM
- disks
- filesystems
- network interfaces
- kernel statistics

**Examples:**

```text
node_memory_MemAvailable_bytes
node_cpu_seconds_total
node_uname_info
```

Node Exporter runs as a DaemonSet.

Node Exporter requires access to host resources such as:

```text
/proc
/sys
/
hostNetwork
hostPID
```

The cluster enforces the Kubernetes baseline Pod Security policy by default, which correctly rejected Node Exporter because these host-level features are forbidden by baseline.

Instead of weakening the entire monitoring namespace, Node Exporter is deployed separately:
```text
monitoring
├── Prometheus
└── kube-state-metrics
    → baseline security

node-monitoring
└── node-exporter
    → privileged Pod Security exception
```

This follows the principle of least privilege: only the component that needs host access receives the exception.

### kubelet and cAdvisor

Prometheus also scrapes metrics exposed by the Kubernetes kubelet.

cAdvisor provides container-level resource metrics such as:
```text
container_cpu_usage_seconds_total
container_memory_working_set_bytes
machine_cpu_cores
machine_memory_bytes
```

This gives a different view from Node Exporter:

```text
node-exporter
→ host / operating-system metrics

cAdvisor
→ container resource usage

kube-state-metrics
→ Kubernetes object state
```

Together they provide complementary information about the cluster.

### Current Prometheus targets

The Prometheus Targets page currently shows healthy scrape targets for:
```text
kubernetes-api-servers
kubernetes-nodes
kubernetes-nodes-cadvisor
kubernetes-pods
kubernetes-service-endpoints
prometheus
```

All discovered targets are currently UP.

Some useful first PromQL queries are:

```text
up
node_uname_info
node_memory_MemAvailable_bytes
machine_cpu_cores
kube_node_status_allocatable{resource="cpu"}
```

### Disabled components

#### Pushgateway

Pushgateway is disabled:

```yaml
prometheus-pushgateway:
  enabled: false
```

Prometheus normally pulls metrics directly from long-running targets.

Pushgateway is mainly useful for short-lived batch jobs that may disappear before Prometheus has time to scrape them.

There is currently no workload requiring it, so it is not deployed.

#### Alertmanager

Alertmanager is also currently disabled.

It will later be used to receive alerts from Prometheus and route notifications to systems such as email or messaging services.

It is intentionally postponed until Prometheus metrics and queries are well understood.

### GitOps

Monitoring infrastructure is managed through Argo CD.

Current Applications include:

```text
root
├── prometheus
├── node-exporter
├── cilium-config
└── secrets
```

Changes should be made in Git and reconciled by Argo CD rather than manually applying resources with kubectl.

Next steps

The next monitoring steps are:

1. Deploy Grafana through Argo CD.
2. Configure Prometheus as the Grafana data source.
3. Explore and create Kubernetes dashboards.
4. Decide on persistent storage for Prometheus.
5. Keep approximately one week of persistent metrics.
6. Later add useful alerts with Alertmanager.
7. Eventually expose additional Cilium/Hubble metrics to Prometheus.

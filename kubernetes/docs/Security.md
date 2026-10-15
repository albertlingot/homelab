# Kubernetes security

Security settings are declared with the workloads they protect. This guide records the settings verified in the current repository and rendered chart manifests, explains namespace-level Pod Security Admission (PSA) labels, and gives a repeatable review procedure.

## Workload container baseline

For ordinary application containers, aim for:

```yaml
securityContext:
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true
  capabilities:
    drop:
      - ALL
```

At the Pod level, set an image-compatible non-root identity and seccomp profile:

```yaml
securityContext:
  runAsNonRoot: true
  runAsUser: 10000 # Choose an identity supported by the image
  runAsGroup: 10000
  seccompProfile:
    type: RuntimeDefault
```

These are targets, not blindly universal settings. Inspect the image, entrypoint, every init/sidecar container, and volume ownership first. A read-only root filesystem still permits writing to mounted volumes. Mount only the specific scratch/data directories the process needs, and ensure those paths are writable by its non-root identity. Drop capabilities only when the process does not require them.

These controls prevent root execution or reduce privileges; they do not remove a shell from an image or prevent a permitted non-root process from invoking one. Image choice and runtime controls are separate decisions.

## Verified applications

| Workload | Identity and Pod controls | Container controls | Writable paths / notes |
|---|---|---|---|
| Draw.io | UID `1001`, GID `999`, `fsGroup: 999`, non-root, `RuntimeDefault` seccomp; API token automount disabled | No privilege escalation; all capabilities dropped | Root filesystem remains writable because the image entrypoint edits Tomcat configuration and generates a keystore at startup. Do not enable read-only root without replacing/preparing that startup behavior and providing required writable runtime paths. |
| BentoPDF | UID/GID `101`, non-root, `fsGroup: 101` | Read-only root, no privilege escalation, all capabilities dropped, `RuntimeDefault` seccomp | Chart provides writable volumes for `/etc/nginx/tmp`, `/var/cache/nginx`, and `/var/run`. `apps-pdfs/default` ServiceAccount disables API token automount. |
| Grafana | UID/GID/fsGroup `472`, non-root, `RuntimeDefault` seccomp; API token automount disabled | Read-only root, no privilege escalation, all capabilities dropped | Chart mounts `/tmp`, `/var/lib/grafana`, search data, and dashboard configuration. Persistence is disabled, so local Grafana data is ephemeral. |
| Prometheus | UID/GID/fsGroup `65534`, non-root, `RuntimeDefault` seccomp | Read-only root, no privilege escalation, all capabilities dropped | Persistent volume at `/data`; ConfigMap is mounted at `/etc/config`. Service-account token remains necessary for Kubernetes discovery/scraping. |
| Prometheus config reloader | Inherits Prometheus Pod identity and seccomp | Read-only root, no privilege escalation, all capabilities dropped | Watches `/etc/config` and calls Prometheus' reload endpoint. |
| kube-state-metrics | UID/GID/fsGroup `65534`, non-root, `RuntimeDefault` seccomp | Read-only root, no privilege escalation, all capabilities dropped | Needs its ServiceAccount token to read Kubernetes API resources. |

The Grafana, Prometheus, and kube-state-metrics manifests were rendered from their pinned Helm charts and checked for Pod and container contexts, init containers, and writable mounts. Recheck generated manifests after chart upgrades or enabling features such as plugins, persistence, image downloads, or sidecars.

## Service-account tokens

Kubernetes normally projects a ServiceAccount token into Pods. Disable automount when an application does not call the Kubernetes API:

- Draw.io sets `automountServiceAccountToken: false` in its Pod template.
- Grafana sets `automountServiceAccountToken: false` in chart values.
- BentoPDF uses the namespace's `default` ServiceAccount, managed in Git with `automountServiceAccountToken: false`.
- Prometheus and kube-state-metrics retain tokens because their API discovery and collection requires them.

Changing a ServiceAccount does not mutate already-created Pods. Replace the Pods before verifying token removal. The Pod's `automountServiceAccountToken` may be `null` when it inherits `false` from its ServiceAccount; check the projected volumes as well.

Inspect Pod security settings and token volumes:

```bash
kubectl get pods -A -o json | jq '
  .items[]
  | {
      namespace: .metadata.namespace,
      pod: .metadata.name,
      serviceAccount: .spec.serviceAccountName,
      podAutomount: .spec.automountServiceAccountToken,
      podSecurityContext: .spec.securityContext,
      tokenVolumes: [
        .spec.volumes[]?
        | select(any(.projected.sources[]?; has("serviceAccountToken")))
        | .name
      ],
      containers: [
        .spec.containers[]
        | {name, image, securityContext, volumeMounts}
      ],
      initContainers: [
        .spec.initContainers[]?
        | {name, image, securityContext, volumeMounts}
      ]
    }'
```

## Pod Security Admission

PSA labels are currently set explicitly on two infrastructure namespaces:

- `node-monitoring`: enforce `privileged`; audit and warn at `restricted` (version `v1.36`), to accommodate host-level node-exporter access while surfacing restricted-policy violations.
- `longhorn-system`: enforce `privileged` for storage components that need host-level access.

These are namespace-specific exceptions. The workload namespaces and `monitoring` namespace do not currently declare PSA labels in their repository Namespace manifests. Do not infer that they are enforced at `restricted` based on these files; enforcement can also be configured outside this repository. Check live namespaces and cluster admission configuration before relying on a policy.

The next incremental step is to add `warn` and `audit` labels at `restricted` to workload namespaces, inspect violations, remediate where practical, then enforce after validation. Infrastructure components should be evaluated separately rather than forcing a single profile on workloads with different host/device requirements.

## Chart review procedure

For each Helm-managed workload:

1. Render the exact chart version with the repository's values.
2. Inspect every Deployment, StatefulSet, DaemonSet, Job, hook Pod, container, sidecar, and init container.
3. Check `runAsNonRoot`, UID/GID, seccomp, privilege escalation, capabilities, privileged/host settings, and `readOnlyRootFilesystem`.
4. Match writable application paths to explicit PVC or `emptyDir` mounts and verify volume ownership.
5. Check ServiceAccount token mounting and whether the application actually needs API access.
6. Deploy through Argo CD and verify rollout, logs, probes, persistence, and application behavior.

Example chart rendering:

```bash
helm template <release> <chart> \
  --repo <helm-repository> \
  --version <pinned-version> \
  --namespace <namespace> \
  -f <repository-values-file>
```

For Argo CD multi-source Applications, `argocd app manifests <application>` can inspect the generated desired manifests. Compare desired and live Pods after rollout; admission defaults and old Pod templates can make live state differ from a local chart render.

## Infrastructure exceptions

Host-level networking, storage, and monitoring components need component-specific review. For example, Cilium configures network capabilities and Longhorn accesses node storage; node-exporter reads host information and runs in the separately labeled `node-monitoring` namespace. These exceptions should be limited to the infrastructure components that require them and should not be copied into ordinary application workloads.

## Related guides

- [Workloads](Workloads.md)
- [Monitoring](Monitoring.md)
- [Cilium networking](Cilium.md)

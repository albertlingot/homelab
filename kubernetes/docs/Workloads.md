# Application workloads

User-facing applications live under `apps/workloads/` and are deployed to separate namespaces. Their Argo CD Applications are declared in `apps/applications/` and grouped under the `workloads` AppProject.

| Application | Namespace | Deployment source | Route |
|---|---|---|---|
| Draw.io | `apps-drawio` | Repository manifests in `apps/workloads/drawio/`; image `jgraph/drawio:32.4.1` | `draw.albertlingot.eu`, service port 8080 |
| BentoPDF | `apps-pdfs` | Upstream Helm chart `v2.8.8`; local values and route in `apps/workloads/bentopdf/` | `pdfs.albertlingot.eu`, service port 80 |

Both applications are currently routed through `lan-gateway` in `kube-system`. Routes use HTTPS, with HTTP-to-HTTPS redirects. The Gateway terminates TLS using the wildcard certificate issued by cert-manager. See [Cilium networking](Cilium.md) for Gateway, DNS, and certificate details.

## Draw.io

Draw.io is a Deployment with one replica. It serves HTTP on container port 8080 behind the cluster Service and Gateway. The `DRAWIO_SERVER_URL` environment variable is set to `https://draw.albertlingot.eu/`.

Its Pod runs as non-root UID `1001`, GID `999`, with `RuntimeDefault` seccomp and `fsGroup: 999`. The container disables privilege escalation and drops all Linux capabilities. The Pod does not automount a Kubernetes API token.

The image startup script writes runtime configuration and a generated self-signed keystore inside Tomcat's installation directory, including the `DRAWIO_SERVER_URL` configuration. The container therefore currently uses the image's writable root filesystem. A read-only root filesystem is intentionally not enabled: it would require preparing the application configuration before Tomcat starts and explicitly mounting its runtime-writable paths. This is a known follow-up, not a restriction to apply as a standalone securityContext change.

## BentoPDF

BentoPDF uses the upstream chart's default non-root identity (UID/GID `101`) and its chart security defaults: read-only root filesystem, no privilege escalation, all capabilities dropped, and `RuntimeDefault` seccomp. The chart mounts writable `emptyDir` volumes at `/etc/nginx/tmp`, `/var/cache/nginx`, and `/var/run` for Nginx runtime files.

The chart's Deployment does not specify a service account, so it uses Kubernetes' automatically created `default` ServiceAccount in `apps-pdfs`. The repository manages that ServiceAccount in `apps/workloads/bentopdf/serviceaccount.yaml` and sets `automountServiceAccountToken: false`. This prevents the BentoPDF Pod from receiving an unnecessary Kubernetes API token. The setting applies to new Pods using that account in this namespace.

The chart values currently disable its optional Ingress, Gateway, and HTTPRoute generation. The repository manages the HTTPRoute separately in `httproute.yaml`.

## Deploying and verifying changes

Make changes in Git and let Argo CD reconcile the Applications. The BentoPDF Application combines the upstream Helm chart with repository values and additional manifests from its workload directory. Draw.io is deployed directly from its Kustomize directory.

Check synchronization and health in Argo CD, then inspect the running Pods:

```bash
kubectl get pods -n apps-drawio
kubectl get pods -n apps-pdfs
```

To inspect the Pod security contexts, identities, token mounts, and storage mounts in both namespaces, use:

```bash
kubectl get pods -A -o json | jq '
  .items[]
  | select(.metadata.namespace == "apps-drawio" or .metadata.namespace == "apps-pdfs")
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

For BentoPDF, the Pod-level automount field may be `null` because the setting is inherited from the `default` ServiceAccount. Confirm the ServiceAccount itself and confirm `tokenVolumes` is empty:

```bash
kubectl get serviceaccount default -n apps-pdfs -o json \
  | jq '.automountServiceAccountToken'
```

After changing a ServiceAccount's automount setting, existing Pods keep their existing Pod specification and volumes. Replace/restart the workload Pod before verifying that no token volume remains.

Review application logs and verify the HTTPRoute remains accepted and the application works through its normal hostname after security or image changes.

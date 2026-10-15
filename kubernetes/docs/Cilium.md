# Cilium networking

Cilium provides Kubernetes networking for the cluster. It is first installed during cluster bootstrap, because the cluster needs a CNI before Argo CD can deploy the rest of the platform. Argo CD subsequently manages the Helm release configuration and additional Cilium resources.

## Configuration sources

- Bootstrap Helm values: `bootstrap/cilium/cilium-values.yaml`
- Argo CD Application: `apps/applications/cilium.yaml`
- Gateway and Cilium networking resources: `apps/infrastructure/cilium/`
- Detailed Gateway API CRD bootstrap instructions: [Kubernetes README](../README.md#bootstrap)

The current Cilium chart version is `1.20.2`. Its configuration enables Kubernetes IPAM, kube-proxy replacement, Gateway API, and L2 announcements. The cluster uses Talos with the Kubernetes service exposed at `localhost:7445` for the Cilium bootstrap configuration.

## LoadBalancer address allocation

`CiliumLoadBalancerIPPool` named `first-pool` allocates addresses in:

```text
192.168.30.100–192.168.30.129
```

The `CiliumL2AnnouncementPolicy` announces LoadBalancer IPs on interface `eth0`. These addresses must be reserved and must not conflict with DHCP leases, static hosts or other LoadBalancer services on the LAN.

The Gateway currently declares address `192.168.30.100`. 

## Gateway API

The `lan-gateway` Gateway is in `kube-system`, uses the `cilium` GatewayClass, and has:

- An HTTP listener on port 80.
- A wildcard HTTPS listener for `*.albertlingot.eu` on port 443.
- TLS termination using the `lan-gateway-tls` Secret, issued by cert-manager.
- Route attachment allowed from namespaces in any namespace (`allowedRoutes.namespaces.from: All`).

The routes for Argo CD, Grafana, Draw.io, and BentoPDF currently attach to this Gateway. They use HTTPS, and each also defines an HTTP-to-HTTPS redirect. This Gateway separation is a routing arrangement, not an independent Cilium proxy or a complete security boundary.

The Gateway is assigned `192.168.30.100`, and its ExternalDNS target annotation also specifies `192.168.30.100`.

### Route inventory

| Hostname | Namespace | Backend | DNS label |
|---|---|---|---|
| `argocd.albertlingot.eu` | `argocd` | `argocd-server:80` | `external-dns=enabled` |
| `grafana.albertlingot.eu` | `monitoring` | `grafana:80` | `external-dns=enabled` |
| `draw.albertlingot.eu` | `apps-drawio` | `drawio:8080` | `external-dns=enabled` |
| `pdfs.albertlingot.eu` | `apps-pdfs` | `bentopdf:80` | `external-dns=enabled` |

ExternalDNS is configured to watch Gateway HTTPRoutes, filter to `albertlingot.eu`, and use the `lan-gateway` in `kube-system`. It sends DNS updates to AdGuard through its webhook provider. Routes need the `external-dns=enabled` label to be selected.

## Certificate flow

cert-manager uses a Cloudflare DNS-01 solver for `albertlingot.eu`. The wildcard certificate resource requests `*.albertlingot.eu` and stores the result in `kube-system/lan-gateway-tls`. The HTTPS listener references that Secret to terminate TLS at the Gateway.

Certificate and issuer resources are under `apps/infrastructure/security/cert-manager/`; the cert-manager Helm Application is `apps/applications/cert-manager.yaml`.

## Network policy and boundary notes

The repository currently configures Cilium as the CNI and Gateway API controller, but does not define CiliumNetworkPolicy resources for 
workload isolation. Gateway routing determines which HTTPRoutes can receive traffic; it does not, by itself, prevent an application Pod 
from initiating connections to other cluster services.

Likewise, assigning distinct Gateway addresses does not create a firewall boundary by itself. OPNsense rules, routing, and DNS determine 
which external client networks can reach those addresses. Current HTTPRoute attachments allow all namespaces, so a future least-privilege 
change should replace that broad attachment policy with intentional namespace selection and separately add workload network policies.

## Useful checks

```bash
kubectl get gatewayclass
kubectl get gateways -A
kubectl get httproutes -A
kubectl get ciliuml2announcementpolicy,ciliumloadbalancerippool
```

Inspect Gateway and route status conditions when debugging attachment, address allocation, TLS, or backend connectivity:

```bash
kubectl describe gateway lan-gateway -n kube-system
kubectl describe httproute -A
```

For Cilium state and diagnostics:

```bash
kubectl get pods -n kube-system -l k8s-app=cilium
kubectl get services -A -o wide
```

Refer to the [Cilium documentation](https://docs.cilium.io/en/stable/) and the [Gateway API documentation](https://gateway-api.sigs.k8s.io/docs/) for supported features and troubleshooting guidance.

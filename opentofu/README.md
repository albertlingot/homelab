# Deploy k8s cluster

In order to learn automation and Infrastructure as Code, I decided to use OpenTofu in order to create in a declarative way my VMs on my Proxmox server. I could have used Terraform but I wanted to stick with open-source tools.

As stated before, I'm going to use Opentofu to provision VMs in order to configure Talos Linux. After the VMs provision with opentofu, Cilium will be setup in order to use it as the Container Network Interface.

This OpenTofu configuration automates the deployment of a high-availability Talos Linux Kubernetes cluster on Proxmox VE. It handles image downloading, virtual machine creation, Talos machine configuration generation, cluster bootstrapping, and kubeconfig/talosconfig extraction.

## To run this Terraform config

```bash
tofu init
tofu plan -var-file "secrets.tfvars"
tofu apply -var-file "secrets.tfvars" -parallelism=2
tofu destroy -var-file "secrets.tfvars"
```

I use the option '-parallelism=2' because the I/O on my homelab cannot handle the simultaneous cloning
of 3 VMs. 

## Prerequisities

- Proxmox VE Server: Accessible via API and SSH.  
- OpenTofu: Installed locally (v1.0+).  
- Credentials: A Proxmox API token and SSH access for provisioning.  
- Talos Image: Pre-built image schematic from the Talos Image Factory containing the qemu-guest-agent, iscsi-tools, and util-linux-tools extensions.

## Providers used

- Proxmox : bpg/proxmox:0.111.1, it handles images and VM provisioning on PVE.
- talos : siderolabs/talos:0.11.0, Generates machine secrets, applies OS configs, and bootstraps the cluster. 

## Architecture & Infrastructure Overview
1. Image Management
- The proxmox_virtual_environment_download_file resource directly pulls the specified Talos Linux .raw.xz image from the Talos Image Factory into Proxmox storage, decompressing it via Zstandard (zst) on the fly.  
2. VM Provisioning (proxmox_virtual_environment_vm)
- High-Performance Storage: Configured with scsi_hardware = "virtio-scsi-single" and iothread = true to allow dedicated IO threads per disk.
- Dynamic Data Disks: Uses dynamic blocks to conditionally attach dedicated secondary storage disks (scsi1) based on the add_data_disk variable map.
- QEMU Guest Agent: Enabled inside the VM configuration to report runtime network state and IPs back to OpenTofu.
- Sequential Booting: Applies startup delays (up_delay) and execution orders (order) to prevent storage I/O bottlenecks during cluster deployment.
3. Talos Configuration
- CNI Hand-off: Cluster CNI is explicitly set to name = "none" to prepare the cluster for Cilium.
- Kube-Proxy Disabled: Disables standard kube-proxy (proxy.disabled = true) to enable Cilium eBPF host-routing replacement.
- Control Plane Scheduling: allowSchedulingOnControlPlanes is set to true to utilize all control plane nodes for workload scheduling.
- Virtual IP (VIP): Configures shared cluster API VIP access across control plane interfaces (eth0).  

## Talos Image
Use the [Talos Image Factory](https://factory.talos.dev/) in order to find images to download.
Settings I chose : 
- Cloud server
- Look for latest version, mine : 1.13.9
- Nocloud (again, Proxmox)
- amd64
- qemu-guest-agent System extension (important for Proxmox), iscsi-tools and util-linux-tools for LongHorn

- Add custom machine configuration for the partitions to be encrypted : 
```yaml
apiVersion: v1alpha1
kind: VolumeConfig
name: STATE
encryption:
  provider: luks2
  keys:
    - nodeID: {}
      slot: 0
---
apiVersion: v1alpha1
kind: VolumeConfig
name: EPHEMERAL
encryption:
  provider: luks2
  keys:
    - nodeID: {}
      slot: 0
```

## Secrets
Your secrets.tfvars should look like this :

```
# --- AUTHENTICATION & ENDPOINT ---
proxmox_api_url   = "https://192.168.30.50:8006/api2/json"
proxmox_api_token = "API_TOKEN"

# --- INFRASTRUCTURE SETTINGS ---
proxmox_node       = "pve1"
image_datastore_id = "local"
vm_datastore_id    = "local-lvm"
network_bridge     = "vmbr0"
keyboard           = "fr"

# --- SSH ACCESS ---
proxmox_ssh_user = "root"
proxmox_ssh_port = 2244

# --- TALOS CONFIGURATION ---
talos_version          = "1.13.9"
talos_image_factory_id = "88d1f7a5c4f1d3aba7df787c448c1d3d008ed29cfb34af53fa0df4336a56040b"
cluster_vip            = "192.168.30.130"
kubernetes_version     = "1.36.4"

# --- NODES CONFIGURATION ---
k8s_nodes = {
  "k8s-cp-1" = {
    id             = 110
    cpu            = 2
    sockets        = 1
    cpu_type       = "x86-64-v2-AES"
    memory         = 8192
    ip             = "192.168.30.131"
    order          = 1
    delay          = 60
    root_disk_size = 40
    data_disk_size = 230
    add_data_disk  = true
  }
  "k8s-cp-2" = {
    id             = 111
    cpu            = 2
    sockets        = 1
    cpu_type       = "x86-64-v2-AES"
    memory         = 8192
    ip             = "192.168.30.132"
    order          = 2
    delay          = 0
    root_disk_size = 40
    data_disk_size = 230
    add_data_disk  = true
  }
  "k8s-cp-3" = {
    id             = 112
    cpu            = 2
    sockets        = 1
    cpu_type       = "x86-64-v2-AES"
    memory         = 8192
    ip             = "192.168.30.133"
    order          = 2
    delay          = 0
    root_disk_size = 40
    data_disk_size = 230
    add_data_disk  = true
  }
}
```

## Extract Cluster Credentials
Export the generated client configurations directly to your local environment:  
```bash
mkdir -p ~/.kube ~/.talos

# Extract Kubeconfig
tofu output -raw kubeconfig > ~/.kube/config
chmod 600 ~/.kube/config

# Extract Talosconfig
tofu output -raw talosconfig > ~/.talos/config
chmod 600 ~/.talos/config

# Configure endpoint target
talosctl config endpoint 192.168.30.130
talosctl config node 192.168.30.131

# Check Talos OS health & Node status 
talosctl health
kubectl get nodes
```

Node Status will be Notready since there are no CNI installed. After Cilium installation and setup, it will be working.

## Install Cilium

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
  --set kubeProxyReplacement=true \
  --set k8sServiceHost=192.168.30.130 \
  --set k8sServicePort=6443 \
  --set cgroup.autoMount.enabled=false \
  --set cgroup.hostRoot=/sys/fs/cgroup \
  --set cni.binPath=/var/lib/cni/bin \
  --set l2announcements.enabled=true \
  --set externalIPs.enabled=true \
  --set gatewayAPI.enabled=true \
  --set ipam.mode=kubernetes \
  --set operator.replicas=2 \
  --set securityContext.privileged=true
```

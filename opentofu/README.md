# Deploying a simple Linux VM to my Proxmox server

In order to learn automation and Infrastructure as Code, I decided to use OpenTofu in order to 
create in a declarative way my VMs on my Proxmox server. I could have used Terraform but I wanted to 
stick with Opensource programs.

## Prerequities
Before starting, ensure you have:
- Proxmox VE installed and accessible,
- VM template already created (see related post: )
- OpenTofu installed on your local machine (v1.0+)
- API token to access Proxmox API
- SSH Access enabled on the Proxmox node for snippet deployment 

## To run this Terraform config

```bash
tofu init
tofu plan -var-file "secrets.tfvars"
tofu apply -var-file "secrets.tfvars -parallelism=2"
```

I use the option '-parallelism=2' because the I/O on my homelab cannot handle the simultaneous cloning
of 3 VMs. 

## Qemu agent
For OpenTofu to successfully validate the creation of a VM, it waits for the Proxmox hypervisor to 
report the machine's final IP address. This communication requires the QEMU Guest Agent to be 
installed and running inside the guest OS.

However, "Cloud" images (such as Debian .qcow2 files) are stripped down and do not include 
this agent by default.

Instead of manually installing the agent inside the Proxmox template, we use the proxmox\_virtual\_environmenti\_file 
resource to inject a custom Cloud-Init configuration (snippet).

This resource creates a YAML file on the Proxmox server, instructing the VM to automatically install 
and start the agent during its very first boot:

```hcl
resource "proxmox_virtual_environment_file" "cloud_config" {
  content_type = "snippets"
  datastore_id = "local" # The datastore must support "Snippets" content type
  node_name    = var.proxmox_node

  source_raw {
    data = <<EOF
#cloud-config
package_update: true
packages:
  - qemu-guest-agent
runcmd:
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
EOF
    file_name = "k3s-cloud-config.yaml"
  }
}
```

## Secrets
Your secrets.tfvars should look like this :

```
# --- AUTHENTICATION & ENDPOINT ---
proxmox_api_url         = "https://192.168.30.50:8006/api2/json"
proxmox_api_token       = "<TOKEN_ID>=<SECRET>"

# --- INFRASTRUCTURE SETTINGS ---
proxmox_node            = "pve1"
template_vm_id          = 9000
datastore_id            = "local-lvm"
network_bridge          = "vmbr0"
keyboard                = "fr"


# --- SSH ACCESS ---
proxmox_ssh_user        = "root"
proxmox_ssh_port        = 22
proxmox_ssh_address     = "192.168.30.50"
ssh_public_key          = "ssh-ed25519 AAAAC3NzaC1..." 

# --- NODES CONFIGURATION ---
k3s_nodes = {
    "k3s-master-tofu"   = {
        id              = 110
        cpu             = 2
        sockets         = 1
        cpu_type        = "x86-64-v2-AES"
        memory          = 4096
        ip              = "192.168.30.130"
        order           = 1
        delay           = 60
        root_disk_size  = 16
        data_disk_size  = 0
        add_data_disk   = false
    }
    "k3s-worker-1-tofu" = {
        id              = 111
        cpu             = 2
        sockets         = 1
        cpu_type        = "x86-64-v2-AES"
        memory          = 2048
        ip              = "192.168.30.131"
        order           = 2
        delay           = 0
        root_disk_size  = 16
        data_disk_size  = 15
        add_data_disk   = true
    }
    "k3s-worker-2-tofu" = {
        id              = 112
        cpu             = 2
        sockets         = 1
        cpu_type        = "x86-64-v2-AES"
        memory          = 2048
        ip              = "192.168.30.132"
        order           = 2
        delay           = 0
        root_disk_size  = 16
        data_disk_size  = 15
        add_data_disk   = true
    }
}
```

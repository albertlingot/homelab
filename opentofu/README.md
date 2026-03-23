# Deploying a simple Linux VM to my Proxmox server

In order to learn automation and Infrastructure as Code, I decided to use OpenTofu in order to 
create in a declarative way my VMs on my Proxmox server. I could have used Terraform but I wanted to 
stick with open-source tools.

This directory contains all the OpenTofu configurations required to provision the infrastructure for 
my Kubernetes (K3s) homelab environment.

## 📂 Architecture & Directory Structure

To maintain a clean state, ensure safety against accidental deletions, and separate the lifecycles of 
different components, the infrastructure is split into independent stacks:

* **[`01-template/`](./01-template/README.md) - The "Factory"**
  Handles the downloading of the official Debian 12 Cloud-Init image and provisions the base Proxmox 
Template. This ensures our base image is always clean, reproducible, and ready to be cloned.
  
* **[`02-k3s-cluster/`](./02-k3s-cluster/README.md) - The "Production"**
  Handles the actual deployment of the K3s nodes (Master and Workers). It clones the template created in 
step 1, provisions dynamic data disks, configures IP addresses, and injects the QEMU Guest Agent & SSH 
keys via Proxmox Snippets (Vendor Data).

## Prerequities
Before starting, ensure you have:
- Proxmox VE installed and accessible,
- VM template already created (see related post: )
- OpenTofu installed on your local machine (v1.0+)
- API token to access Proxmox API
- SSH Access enabled on the Proxmox node for snippet deployment 
